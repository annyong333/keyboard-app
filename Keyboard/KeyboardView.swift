import UIKit

/// One slot in the suggestion strip above the keys.
struct StripItem { let text: String; var main = false }

protocol KeyboardHost: AnyObject {
    var layer: Layer { get }
    var shift: Int { get }
    var globe: Bool { get }
    var strip: [StripItem] { get }
    var dark: Bool { get }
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

    override func draw(_ rect: CGRect) {
        guard let host = host, bounds.width > 0 else { return }
        let dark = host.dark
        let bg = dark ? UIColor(white: 0.11, alpha: 1) : UIColor(red: 0.82, green: 0.83, blue: 0.85, alpha: 1)
        let keyC = dark ? UIColor(white: 0.35, alpha: 1) : .white
        let fnC = dark ? UIColor(white: 0.23, alpha: 1) : UIColor(red: 0.67, green: 0.69, blue: 0.73, alpha: 1)
        let hitC = dark ? UIColor(white: 0.56, alpha: 1) : UIColor(red: 0.78, green: 0.80, blue: 0.83, alpha: 1)
        let textC: UIColor = dark ? .white : .black
        let subC = dark ? UIColor(white: 0.56, alpha: 1) : UIColor(white: 0.42, alpha: 1)
        let shadowC = dark ? UIColor.black : UIColor(white: 0.53, alpha: 1)
        bg.setFill(); UIRectFill(bounds)

        // suggestion strip
        let slot = bounds.width / 3
        for (i, item) in host.strip.prefix(3).enumerated() {
            let font = item.main ? UIFont.boldSystemFont(ofSize: 17) : UIFont.systemFont(ofSize: 17)
            let para = NSMutableParagraphStyle(); para.alignment = .center; para.lineBreakMode = .byTruncatingTail
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: item.main ? textC : subC, .paragraphStyle: para]
            let r = CGRect(x: slot * CGFloat(i) + 6, y: (Self.stripH - font.lineHeight) / 2, width: slot - 12, height: font.lineHeight)
            (item.text as NSString).draw(in: r, withAttributes: attrs)
            if i > 0 { subC.setFill(); UIRectFill(CGRect(x: slot * CGFloat(i), y: 12, width: 0.5, height: Self.stripH - 24)) }
        }

        let now = Date()
        for k in geometry.keys {
            let r = CGRect(x: k.x, y: Self.stripH + k.y, width: k.w, height: k.h)
            shadowC.setFill(); UIBezierPath(roundedRect: r.offsetBy(dx: 0, dy: 1), cornerRadius: 5).fill()
            let isFn = k.kind == .fn && !(k.id == "shift" && host.shift > 0)
            ((lit[k.id] ?? .distantPast) > now ? hitC : isFn ? fnC : keyC).setFill()
            UIBezierPath(roundedRect: r, cornerRadius: 5).fill()
            var label = k.label
            if k.kind == .letter && host.shift > 0 { label = label.uppercased() }
            if k.id == "shift" && host.shift == 2 { label = "⇪" }
            let size: CGFloat = k.kind == .letter ? 23 : k.kind == .sym ? 21 : (k.id == "shift" || k.id == "del") ? 21 : 15
            let font = UIFont.systemFont(ofSize: size)
            let para = NSMutableParagraphStyle(); para.alignment = .center
            let lr = CGRect(x: r.minX, y: r.midY - font.lineHeight / 2, width: r.width, height: font.lineHeight)
            (label as NSString).draw(in: lr, withAttributes: [.font: font, .foregroundColor: textC, .paragraphStyle: para])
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
