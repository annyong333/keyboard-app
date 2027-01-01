import AVFoundation
import Speech
import UIKit

/// Voice typing: records through WebAudioCapture and turns it into text with Apple's recogniser, on the phone only.
@MainActor
final class Dictation {
    enum State { case idle, starting, listening, finishing }
    private(set) var state = State.idle
    /// How loud you are right now (0-1), for the meter.
    private(set) var level: Float = 0
    var text: String { words.text }

    var onChange: (() -> Void)?
    /// Finished: the text to type (may be empty).
    var onDone: ((String) -> Void)?
    /// It couldn't record or recognise: a message to show.
    var onFail: ((String) -> Void)?

    private var capture: WebAudioCapture?
    private weak var view: UIView?
    private var words = DictationText()
    private var vocabulary: [String] = []
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var session = 0, recognition = 0   // numbers, so late answers from an earlier one are ignored
    private var retried = false, restarts = 0
    private let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: WebAudioCapture.sampleRate, channels: 1, interleaved: true)!

    /// Long enough for a long message, short enough that a forgotten microphone doesn't stay on.
    private static let limit = 180.0

    private static var micAllowed: Bool {
        if #available(iOSApplicationExtension 17.0, *) { return AVAudioApplication.shared.recordPermission == .granted }
        return AVAudioSession.sharedInstance().recordPermission == .granted
    }

    /// Both permissions are given (the Thumbprint app asks for them; a keyboard can't).
    static var allowed: Bool { micAllowed && SFSpeechRecognizer.authorizationStatus() == .authorized }

    /// Get the recording page ready, so the first tap on the mic starts quickly.
    func prepare(in view: UIView) {
        self.view = view
        if capture == nil { makeCapture() }
    }

    private func makeCapture() {
        capture?.tearDown(); capture = nil
        guard let view else { return }
        let c = WebAudioCapture(in: view)
        c.onAudio = { [weak self] data, rms in self?.audio(data, rms) }
        c.onEnded = { [weak self] why in self?.micStopped(why) }
        capture = c
    }

    func start(in view: UIView, vocabulary: [String]) {
        guard state == .idle else { return }
        guard let r = recognizer, r.isAvailable, r.supportsOnDeviceRecognition else {
            fail("Speech recognition isn't ready on this iPhone", "recogniser unavailable"); return
        }
        prepare(in: view)
        session += 1
        words = DictationText(); self.vocabulary = vocabulary
        level = 0; retried = false; restarts = 0
        state = .starting
        listen()
        capture?.start()
        watchForSound()
        let s = session
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.limit) { [weak self] in
            if let self, self.session == s, self.state == .listening { self.finish() }
        }
        onChange?()
    }

    /// The page sometimes hangs without an error. If no sound has come, try once more with a fresh one.
    private func watchForSound() {
        let s = session
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, self.session == s, self.state == .starting else { return }
            self.retry("no sound arrived")
        }
    }

    private func retry(_ why: String) {
        if retried { fail("The microphone didn't start. Try again", why); return }
        retried = true
        makeCapture()
        capture?.start()
        watchForSound()
    }

    /// Done talking: stop recording and wait briefly for the last words.
    func finish() {
        if state == .starting { cancel(); return }
        guard state == .listening else { return }
        state = .finishing
        capture?.stop()
        request?.endAudio()
        let s = session
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            if let self, self.session == s, self.state == .finishing { self.deliver() }
        }
        onChange?()
    }

    func cancel() { guard state != .idle else { return }; reset(); onChange?() }

    /// The keyboard is closing: stop everything and let the page go (an old one can hang when reused).
    func close() { cancel(); capture?.tearDown(); capture = nil }

    private func reset() {
        session += 1; recognition += 1
        state = .idle; level = 0
        capture?.stop()
        task?.cancel(); task = nil; request = nil
    }

    private func deliver() {
        let t = words.text
        note(t.isEmpty ? "Heard nothing" : "Worked")
        reset()
        onDone?(t)
    }

    private func fail(_ message: String, _ why: String) {
        note("\(message) (\(why))")
        reset()
        onFail?(message)
    }

    /// How the last try went, shown in the app's Settings (never what you said).
    private func note(_ s: String) { Store.shared?.set(s, forKey: "voiceStatus") }

    private func micStopped(_ why: String) {
        switch state {
        case .starting: retry(why)
        case .listening: note("Stopped early (\(why))"); finish()
        default: break
        }
    }

    private func audio(_ data: Data, _ rms: Float) {
        let n = data.count / 2
        guard state == .starting || state == .listening, n > 0 else { return }
        if state == .starting {
            guard rms > 0 else { return }   // a page that opened but hears pure silence hasn't really started
            state = .listening
        }
        level = rms
        if let request, let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n)), let out = buf.int16ChannelData {
            buf.frameLength = AVAudioFrameCount(n)
            data.withUnsafeBytes { raw in _ = memcpy(out[0], raw.baseAddress!, n * 2) }
            request.append(buf)
        }
        onChange?()
    }

    // MARK: recognising

    private func listen() {
        recognition += 1
        let id = recognition
        let r = SFSpeechAudioBufferRecognitionRequest()
        r.shouldReportPartialResults = true
        r.requiresOnDeviceRecognition = true   // your voice never leaves the phone
        r.addsPunctuation = true
        r.taskHint = .dictation
        r.contextualStrings = vocabulary
        request = r
        task = recognizer?.recognitionTask(with: r) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let part = result?.speechRecognitionMetadata != nil, final = result?.isFinal == true
            let why = error?.localizedDescription
            DispatchQueue.main.async { self?.heard(id, text, part: part, final: final, error: why) }
        }
    }

    private func heard(_ id: Int, _ text: String?, part: Bool, final: Bool, error: String?) {
        guard id == recognition, state != .idle else { return }
        if let text { words.heard(text, partFinished: part) }
        if final || error != nil {
            if state == .finishing { deliver(); return }
            // It gave up while you're still talking (usually after a long pause): keep what it heard and start it again.
            restarts += 1
            if restarts > 10 {
                if words.text.isEmpty { fail("Speech recognition stopped", error ?? "ended") } else { deliver() }
                return
            }
            words.commit()
            listen()
        }
        onChange?()
    }
}
