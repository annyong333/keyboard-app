import UIKit
import WebKit

/// Records the microphone from inside the keyboard. iOS refuses a keyboard that opens the microphone itself, but a web
/// page shown in the keyboard can: WebKit records in its own process, using the microphone permission you gave the
/// Thumbprint app. So this keeps a tiny, near-invisible page that does nothing but pass the sound back. The page is
/// built in (never fetched) and its security policy stops it from contacting anything.
///
/// Apple doesn't document this, so an iOS update could stop it working. Needs Full Access.
///
/// Adapted from https://github.com/stephancill/ios-keyboard-dictation (MIT License, Copyright (c) 2026 Stephan Cilliers).
@MainActor
final class WebAudioCapture: NSObject {
    static let sampleRate = 16_000.0

    /// 16 kHz mono 16-bit sound, and how loud it is (0-1).
    var onAudio: ((Data, Float) -> Void)?
    /// It stopped by itself, and why. Not called after `stop()`.
    var onEnded: ((String) -> Void)?

    private let webView: WKWebView
    private var ready = false, capturing = false
    private var heartbeat: Timer?

    /// The page must be in the keyboard's view: WebKit slows down or refuses pages that aren't on screen.
    init(in view: UIView) {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: config)
        super.init()
        config.userContentController.add(WeakMessageHandler(self), name: "capture")
        webView.uiDelegate = self
        webView.navigationDelegate = self
        webView.alpha = 0.01
        webView.isUserInteractionEnabled = false
        webView.accessibilityElementsHidden = true
        view.addSubview(webView)
        load()
    }

    /// Pages may only use the microphone from a secure (https) address, so this one is given one. It's never visited.
    private func load() { ready = false; webView.loadHTMLString(Self.page, baseURL: URL(string: "https://thumbprint.invalid/")) }

    /// Start recording, or as soon as the page has loaded.
    func start() {
        guard !capturing else { return }
        capturing = true
        if ready { begin() }
    }

    private func begin() {
        // The page stops recording by itself when these stop coming (the keyboard closed or crashed).
        heartbeat = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.webView.evaluateJavaScript("captureHeartbeat()", completionHandler: nil) }
        }
        webView.evaluateJavaScript("startCapture(); 0") { [weak self] _, error in
            if let error { self?.ended(error.localizedDescription) }
        }
    }

    func stop() {
        heartbeat?.invalidate(); heartbeat = nil
        guard capturing else { return }
        capturing = false
        webView.evaluateJavaScript("stopCapture(); 0", completionHandler: nil)
    }

    func tearDown() {
        stop()
        onAudio = nil; onEnded = nil
        webView.stopLoading()
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "capture")
        webView.removeFromSuperview()
    }

    private func ended(_ why: String) {
        heartbeat?.invalidate(); heartbeat = nil
        guard capturing else { return }
        capturing = false
        onEnded?(why)
    }

    fileprivate func handle(_ body: Any) {
        guard let m = body as? [String: Any], let type = m["type"] as? String else { return }
        switch type {
        case "ready":
            ready = true
            if capturing { begin() }
        case "audio":
            guard capturing, let s = m["data"] as? String, let data = Data(base64Encoded: s) else { return }
            onAudio?(data, (m["rms"] as? NSNumber)?.floatValue ?? 0)
        case "ended": ended(m["reason"] as? String ?? "unknown")
        default: break
        }
    }

    private static let page = """
    <!doctype html><html><head>
    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'">
    </head><body><script>
    const targetRate = 16000;
    const post = message => window.webkit.messageHandlers.capture.postMessage(message);
    const encode = samples => {
      const bytes = new Uint8Array(samples.buffer, 0, samples.length * 2);
      let binary = '';
      for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
      return btoa(binary);
    };
    let lastHeartbeat = performance.now();
    let stopCurrent = () => {};
    window.captureHeartbeat = () => { lastHeartbeat = performance.now(); };
    window.stopCapture = () => stopCurrent();
    window.startCapture = async () => {
      stopCurrent();
      let stopping = false, stream, context, source, processor, sink, watchdog;
      const session = navigator.audioSession;
      const previousType = session ? session.type : 'auto';
      const cleanup = () => {
        if (stopping) return;
        stopping = true;
        clearInterval(watchdog);
        if (processor) { processor.onaudioprocess = null; processor.disconnect(); }
        if (source) source.disconnect();
        if (sink) sink.disconnect();
        if (stream) stream.getTracks().forEach(track => track.stop());
        if (context) { context.onstatechange = null; context.close().catch(() => {}); }
        if (session) { session.onstatechange = null; try { session.type = previousType; } catch (_) {} }
      };
      const ended = reason => { if (!stopping) { cleanup(); post({ type: 'ended', reason }); } };
      stopCurrent = cleanup;
      try {
        if (session) { try { session.type = 'play-and-record'; } catch (_) {} }
        stream = await navigator.mediaDevices.getUserMedia({
          audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true },
        });
        if (stopping) { stream.getTracks().forEach(track => track.stop()); return; }
        stream.getAudioTracks()[0].onended = () => ended('track ended');
        // Made only now: creating one earlier can interrupt music while the keyboard is just showing.
        context = new AudioContext({ latencyHint: 'interactive' });
        await context.resume();
        if (stopping) { context.close().catch(() => {}); return; }
        processor = context.createScriptProcessor(1024, 1, 1);
        sink = context.createGain();
        sink.gain.value = 0;
        processor.connect(sink);
        sink.connect(context.destination);
        source = context.createMediaStreamSource(stream);
        source.connect(processor);
        context.onstatechange = () => { if (context.state !== 'running') ended('audio ' + context.state); };
        if (session) session.onstatechange = () => { if (session.state === 'interrupted') ended('interrupted'); };
        lastHeartbeat = performance.now();
        watchdog = setInterval(() => { if (performance.now() - lastHeartbeat > 3000) ended('keyboard closed'); }, 500);
        const step = context.sampleRate / targetRate;
        let position = 0, sum = 0, count = 0;
        processor.onaudioprocess = event => {
          const input = event.inputBuffer.getChannelData(0);
          const output = new Int16Array(Math.ceil(input.length / step) + 1);
          let written = 0, energy = 0;
          for (const sample of input) {
            energy += sample * sample; sum += sample; count += 1; position += 1;
            if (position >= step) {
              position -= step;
              output[written++] = Math.max(-1, Math.min(1, sum / count)) * 32767;
              sum = 0; count = 0;
            }
          }
          if (written > 0) post({ type: 'audio', data: encode(output.subarray(0, written)), rms: Math.sqrt(energy / input.length) });
        };
      } catch (error) {
        ended(error.name + ': ' + error.message);
      }
    };
    post({ type: 'ready' });
    </script></body></html>
    """
}

extension WebAudioCapture: WKUIDelegate, WKNavigationDelegate {
    /// Skips the web page's own question; the iPhone's microphone permission still applies.
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType, decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) {
        decisionHandler(type == .microphone ? .grant : .deny)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        ended("WebKit stopped")
        load()
    }
}

/// The page holds on to whatever receives its messages; this keeps it from keeping the recorder alive.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WebAudioCapture?
    init(_ target: WebAudioCapture) { self.target = target }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.handle(message.body)
    }
}
