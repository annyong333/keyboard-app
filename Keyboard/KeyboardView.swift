import UIKit

/// One slot in the suggestion strip above the keys.
struct StripItem { let text: String; var main = false }

protocol KeyboardHost: AnyObject {
    var layer: Layer { get }
    var shift: Int { get }
    var globe: Bool { get }
    var strip: [StripItem] { get }
    var dark: Bool { get }
    /// Taps learned from so far, shown in the empty suggestion bar so you can see the keyboard learning.
    var learnedTaps: Int { get }
    /// When the keyboard last learned from a word: the thumbprint glows for a moment.
    var lastLearned: Date { get }
    /// A finger landed at (x, y) points on a keyboard `w` points wide. Returns the key it was read as.
    func onTap(_ x: Double, _ y: Double, _ w: Double) -> Key?
    func onDeleteRepeat()
    func onStrip(_ i: Int)
}

/// Draws the suggestion strip and the keys, and reports where each finger lands.
final class KeyboardView: UIView, UIInputViewAudioFeedback {
    static let stripH = 44.0
    weak var host: KeyboardHost?
    private var lit: [String: Date] = [:]
    private var delTouch: UITouch?
    private var repeatTimer: Timer?

    var enableInputClicksWhenVisible: Bool { true }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isOpaque = true
        contentMode = .redraw
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private var geometry: Geometry { Geometry.of(Double(bounds.width), host?.layer ?? .letters, globe: host?.globe ?? false) }

    // Thumbprint colours: the app icon's blue-to-violet, a little deeper in dark mode.
    private func backgroundColors(_ dark: Bool) -> [CGColor] {
        dark ? [UIColor(red: 0.09, green: 0.11, blue: 0.33, alpha: 1).cgColor, UIColor(red: 0.24, green: 0.09, blue: 0.40, alpha: 1).cgColor]
             : [UIColor(red: 0.15, green: 0.22, blue: 0.66, alpha: 1).cgColor, UIColor(red: 0.44, green: 0.19, blue: 0.75, alpha: 1).cgColor]
    }

    override func draw(_ rect: CGRect) {
        guard let host = host, bounds.width > 0, let ctx = UIGraphicsGetCurrentContext() else { return }
        let dark = host.dark
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: backgroundColors(dark) as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: bounds.width, y: bounds.height), options: [])
        }
        let keyC = dark ? UIColor(white: 1, alpha: 0.22) : .white
        let fnC = UIColor(white: 1, alpha: dark ? 0.10 : 0.24)
        let hitC = dark ? UIColor(white: 1, alpha: 0.45) : UIColor(red: 0.80, green: 0.80, blue: 0.95, alpha: 1)
        let textC: UIColor = dark ? .white : .black
        let onBrand = UIColor.white
        let subC = UIColor(white: 1, alpha: 0.75)
        let shadowC = UIColor(white: 0, alpha: 0.28)

        // suggestion strip
        let slot = bounds.width / 3
        if host.strip.isEmpty {
            // Nothing to suggest: show the thumbprint and how much it has learned. It glows just after it learns.
            let glow = max(0, 1 - Date().timeIntervalSince(host.lastLearned) / 0.9)
            let n = host.learnedTaps
            let note = n == 0 ? "Thumbprint learns as you type" : "Learned from \(n.formatted()) taps"
            let font = UIFont.systemFont(ofSize: 15, weight: .medium)
            let tw = (note as NSString).size(withAttributes: [.font: font]).width
            let gs = 22.0 + 6 * glow
            let x0 = (bounds.width - (tw + 30)) / 2
            Thumbprint.draw(in: CGRect(x: x0 + 11 - gs / 2, y: Self.stripH / 2 - gs / 2, width: gs, height: gs),
                            color: UIColor(white: 1, alpha: 0.75 + 0.25 * glow))
            (note as NSString).draw(at: CGPoint(x: x0 + 30, y: (Self.stripH - font.lineHeight) / 2),
                                    withAttributes: [.font: font, .foregroundColor: subC])
            if glow > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.setNeedsDisplay() } }
        }
        for (i, item) in host.strip.prefix(3).enumerated() {
            let font = item.main ? UIFont.boldSystemFont(ofSize: 17) : UIFont.systemFont(ofSize: 17)
            let para = NSMutableParagraphStyle(); para.alignment = .center; para.lineBreakMode = .byTruncatingTail
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: item.main ? onBrand : subC, .paragraphStyle: para]
            let r = CGRect(x: slot * CGFloat(i) + 6, y: (Self.stripH - font.lineHeight) / 2, width: slot - 12, height: font.lineHeight)
            (item.text as NSString).draw(in: r, withAttributes: attrs)
            if i > 0 { UIColor(white: 1, alpha: 0.35).setFill(); UIRectFill(CGRect(x: slot * CGFloat(i), y: 12, width: 0.5, height: Self.stripH - 24)) }
        }

        let now = Date()
        for k in geometry.keys {
            let r = CGRect(x: k.x, y: Self.stripH + k.y, width: k.w, height: k.h)
            let isFn = k.kind == .fn && !(k.id == "shift" && host.shift > 0)
            if !isFn { shadowC.setFill(); UIBezierPath(roundedRect: r.offsetBy(dx: 0, dy: 1), cornerRadius: 6).fill() }
            ((lit[k.id] ?? .distantPast) > now ? hitC : isFn ? fnC : keyC).setFill()
            UIBezierPath(roundedRect: r, cornerRadius: 6).fill()
            let color = isFn ? onBrand : textC
            if k.kind == .space {
                // The space bar carries the brand, so it's always clear which keyboard is up.
                let label = "Thumbprint", font = UIFont.systemFont(ofSize: 14, weight: .medium)
                let tc = dark ? UIColor(white: 1, alpha: 0.6) : UIColor(red: 0.35, green: 0.30, blue: 0.65, alpha: 1)
                let tw = (label as NSString).size(withAttributes: [.font: font]).width
                let gs = 16.0, x0 = r.midX - (tw + gs + 6) / 2
                Thumbprint.draw(in: CGRect(x: x0, y: r.midY - gs / 2, width: gs, height: gs), color: tc)
                (label as NSString).draw(at: CGPoint(x: x0 + gs + 6, y: r.midY - font.lineHeight / 2), withAttributes: [.font: font, .foregroundColor: tc])
                continue
            }
            var label = k.label
            if k.kind == .letter && host.shift > 0 { label = label.uppercased() }
            if k.id == "shift" && host.shift == 2 { label = "⇪" }
            let size: CGFloat = k.kind == .letter ? 23 : k.kind == .sym ? 21 : (k.id == "shift" || k.id == "del") ? 21 : 15
            let font = UIFont.systemFont(ofSize: size)
            let para = NSMutableParagraphStyle(); para.alignment = .center
            let lr = CGRect(x: r.minX, y: r.midY - font.lineHeight / 2, width: r.width, height: font.lineHeight)
            (label as NSString).draw(in: lr, withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: para])
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let host = host else { return }
        for t in touches {
            let p = t.location(in: self)
            if Double(p.y) < Self.stripH {
                host.onStrip(min(2, max(0, Int(p.x / (bounds.width / 3)))))
                continue
            }
            guard let k = host.onTap(Double(p.x), Double(p.y) - Self.stripH, Double(bounds.width)) else { continue }
            UIDevice.current.playInputClick()
            lit[k.id] = Date().addingTimeInterval(0.11)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in self?.setNeedsDisplay() }
            if k.id == "del" {
                delTouch = t
                repeatTimer?.invalidate()
                repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
                    self?.repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in self?.host?.onDeleteRepeat() }
                }
            }
        }
        setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let d = delTouch, touches.contains(d) { stopRepeat() }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { stopRepeat() }

    func stopRepeat() { delTouch = nil; repeatTimer?.invalidate(); repeatTimer = nil }
}

/// The thumbprint mark from the app icon, drawn as a few broken rings.
enum Thumbprint {
    // Each ring: its size (1 = outermost) and the arc it covers, in turns (0 = right, going clockwise).
    private static let rings: [(Double, Double, Double)] = [
        (0.22, 0.30, 0.95), (0.42, 0.55, 1.30), (0.42, 0.40, 0.48),
        (0.62, 0.70, 1.55), (0.62, 0.58, 0.64), (0.82, 0.85, 1.25), (0.82, 1.32, 1.70),
        (1.0, 0.95, 1.45), (1.0, 1.52, 1.85),
    ]

    static func draw(in r: CGRect, color: UIColor) {
        color.setStroke()
        let cx = r.midX, cy = r.midY, rx = r.width * 0.40, ry = r.height * 0.5
        for (s, a0, a1) in rings {
            let path = UIBezierPath()
            let steps = 24
            for i in 0...steps {
                let a: Double = (a0 + (a1 - a0) * Double(i) / Double(steps)) * 2 * Double.pi
                let ca = CGFloat(Foundation.cos(a)), sa = CGFloat(Foundation.sin(a)), k = CGFloat(s)
                let p = CGPoint(x: cx + rx * k * ca, y: cy + ry * k * sa)
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.lineWidth = max(1.2, r.width / 13)
            path.lineCapStyle = .round; path.lineJoinStyle = .round
            path.stroke()
        }
    }
}
