import UIKit

/// One slot in the suggestion strip above the keys.
struct StripItem { let text: String; var main = false; var wide = false; var emoji = false }   // wide: a message across the whole bar; emoji: added after the word

protocol KeyboardHost: AnyObject {
    var layer: Layer { get }
    var shift: Int { get }
    var globe: Bool { get }
    /// Show a full-stop key (fields where double-space doesn't type one).
    var dot: Bool { get }
    var strip: [StripItem] { get }
    var dark: Bool { get }
    /// The look picked in the app's Settings.
    var theme: Theme { get }
    /// A finger landed at (x, y) points on a keyboard `w` points wide. Returns the key it was read as.
    func onTap(_ x: Double, _ y: Double, _ w: Double) -> Key?
    func onDeleteRepeat()
    func onStrip(_ i: Int)
    /// The thumbprint button (top left): opens the Thumbprint app's Settings.
    func onLogo()
    /// The emoji button (top right): opens or closes the emoji panel.
    func onEmoji()
    /// Which emoji tab is showing (0 = recently used).
    var emojiTab: Int { get }
    /// The keys as they are now (letters, symbols or the emoji panel) for a keyboard `w` points wide.
    func geometry(_ w: Double) -> Geometry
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

    private var geometry: Geometry { host?.geometry(Double(bounds.width)) ?? Geometry.of(Double(bounds.width)) }

    /// Width of the thumbprint button at the left of the suggestion bar.
    static let logoW = 44.0

    private func fill(_ ctx: CGContext, _ colors: [RGBA], _ r: CGRect) {
        if colors.count >= 2, let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                                 colors: colors.map { UIColor(rgba: $0).cgColor } as CFArray, locations: [0, 1]) {
            ctx.saveGState(); ctx.clip(to: r)
            ctx.drawLinearGradient(g, start: r.origin, end: CGPoint(x: r.maxX, y: r.maxY), options: [])
            ctx.restoreGState()
        } else if let c = colors.first { UIColor(rgba: c).setFill(); UIRectFill(r) }
    }

    override func draw(_ rect: CGRect) {
        guard let host = host, bounds.width > 0, let ctx = UIGraphicsGetCurrentContext() else { return }
        let pal = host.theme.palette(dark: host.dark)
        fill(ctx, pal.bg, bounds)
        if !pal.stripBg.isEmpty { fill(ctx, pal.stripBg, CGRect(x: 0, y: 0, width: bounds.width, height: Self.stripH)) }

        // suggestion bar: the thumbprint button, then up to three suggestions
        Thumbprint.draw(in: CGRect(x: Self.logoW / 2 - 11, y: Self.stripH / 2 - 11, width: 22, height: 22), color: UIColor(rgba: pal.mark))
        // The emoji button (top right), the same size as the thumbprint button.
        let eFont = UIFont.systemFont(ofSize: 22), ePara = NSMutableParagraphStyle(); ePara.alignment = .center
        ((host.layer == .emoji ? "⌨️" : "🙂") as NSString).draw(
            in: CGRect(x: bounds.width - Self.logoW, y: (Self.stripH - eFont.lineHeight) / 2, width: Self.logoW, height: eFont.lineHeight),
            withAttributes: [.font: eFont, .paragraphStyle: ePara, .foregroundColor: UIColor(rgba: pal.mark)])
        let x0 = Self.logoW, slot = (bounds.width - 2 * x0) / 3
        let sub = UIColor(rgba: pal.stripText)
        for (i, item) in host.strip.prefix(3).enumerated() {
            let font = item.main ? UIFont.boldSystemFont(ofSize: 17) : UIFont.systemFont(ofSize: 17)
            let para = NSMutableParagraphStyle(); para.alignment = .center; para.lineBreakMode = .byTruncatingTail
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: item.main ? UIColor(rgba: pal.stripMain) : sub, .paragraphStyle: para]
            let w = item.wide ? bounds.width - x0 : slot
            let r = CGRect(x: x0 + slot * CGFloat(i) + 4, y: (Self.stripH - font.lineHeight) / 2, width: w - 8, height: font.lineHeight)
            (item.text as NSString).draw(in: r, withAttributes: attrs)
            if i > 0 { sub.withAlphaComponent(0.4).setFill(); UIRectFill(CGRect(x: x0 + slot * CGFloat(i), y: 12, width: 0.5, height: Self.stripH - 24)) }
        }

        let now = Date()
        let emoji = host.layer == .emoji
        for k in geometry.keys {
            let r = CGRect(x: k.x, y: Self.stripH + k.y, width: k.w, height: k.h)
            if emoji && (k.kind == .sym || k.id.hasPrefix("tab")) {
                // Emoji and tabs sit on the background like Apple's panel; the open tab gets a key behind it.
                let hit = (lit[k.id] ?? .distantPast) > now
                if hit || k.id == "tab\(host.emojiTab)" {
                    UIColor(rgba: hit ? pal.hit : pal.key).setFill(); UIBezierPath(roundedRect: r, cornerRadius: 5).fill()
                }
                let font = UIFont.systemFont(ofSize: k.kind == .sym ? 28 : 20)
                let para = NSMutableParagraphStyle(); para.alignment = .center
                (k.label as NSString).draw(in: CGRect(x: r.minX, y: r.midY - font.lineHeight / 2, width: r.width, height: font.lineHeight),
                                           withAttributes: [.font: font, .paragraphStyle: para, .foregroundColor: UIColor(rgba: pal.keyText)])
                continue
            }
            let isRet = k.id == "ret"
            let isFn = k.kind == .fn && !isRet && !(k.id == "shift" && host.shift > 0)
            if !isFn && !isRet { UIColor(rgba: pal.shadow).setFill(); UIBezierPath(roundedRect: r.offsetBy(dx: 0, dy: 1), cornerRadius: 5).fill() }
            let base = isRet ? pal.ret : isFn ? pal.fn : pal.key
            UIColor(rgba: (lit[k.id] ?? .distantPast) > now ? pal.hit : base).setFill()
            UIBezierPath(roundedRect: r, cornerRadius: 5).fill()
            var label = k.label
            if k.kind == .letter && host.shift > 0 { label = label.uppercased() }
            if k.id == "shift" && host.shift == 2 { label = "⇪" }
            let size: CGFloat = k.kind == .letter ? 23 : k.kind == .sym ? 21 : (k.id == "shift" || k.id == "del") ? 21 : 15
            let font = UIFont.systemFont(ofSize: size)
            let color = UIColor(rgba: isRet ? pal.retText : isFn ? pal.fnText : pal.keyText)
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
                if Double(p.x) < Self.logoW { host.onLogo(); continue }
                if Double(p.x) > Double(bounds.width) - Self.logoW { host.onEmoji(); setNeedsDisplay(); continue }
                let slot = (Double(bounds.width) - 2 * Self.logoW) / 3
                host.onStrip(min(2, max(0, Int((Double(p.x) - Self.logoW) / slot))))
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
