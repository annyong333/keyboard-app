import Foundation

enum Kind { case letter, space, sym, fn }
enum Layer: String { case letters, sym1, sym2 }

/// One key. `ch` is set for the keys the learning model knows (a-z and space); `out` is the text a key types.
/// `half` lets wide keys (space) measure sideways distance from their centre line rather than a single point.
struct Key {
    let id: String
    let ch: Character?
    let out: String?
    let kind: Kind
    let x: Double, y: Double, w: Double, h: Double
    let row: Int
    let label: String
    let half: Double
    var cx: Double { x + w / 2 }
    var cy: Double { y + h / 2 }
}

/// Key positions in points for a keyboard `W` points wide. Same proportions as the web lab and the Android
/// keyboard, so learned offsets mean the same thing everywhere. `dot` adds a full-stop key, for fields where
/// double-space doesn't type one (email, web addresses, passwords, numbers).
final class Geometry {
    let W: Double
    let layer: Layer
    let side = 3.0, gap = 6.0, keyH = 42.0, rowGap = 12.0, top = 8.0
    let keyW: Double, px: Double, py: Double, height: Double
    let keys: [Key]
    let byCh: [Character: Key]

    private init(W: Double, layer: Layer, globe: Bool, dot: Bool) {
        self.W = W
        self.layer = layer
        let side = 3.0, gap = 6.0, keyH = 42.0, rowGap = 12.0, top = 8.0
        let keyW = (W - 2 * side - 9 * gap) / 10
        let px = keyW + gap, py = keyH + rowGap
        self.keyW = keyW; self.px = px; self.py = py
        self.height = top + 4 * keyH + 3 * rowGap + 8

        var keys: [Key] = []
        func add(_ id: String, _ ch: Character?, _ out: String?, _ kind: Kind, _ x: Double, _ r: Int, _ w: Double, _ label: String) {
            keys.append(Key(id: id, ch: ch, out: out, kind: kind, x: x, y: top + Double(r) * py, w: w, h: keyH,
                            row: r, label: label, half: max(0, (w - keyW) / 2)))
        }
        func row(_ chars: String, _ r: Int, _ x0: Double) {
            for (i, c) in chars.enumerated() {
                let s = String(c)
                if layer == .letters { add(s, c, s, .letter, x0 + Double(i) * px, r, keyW, s) }
                else { add(s, nil, s, .sym, x0 + Double(i) * px, r, keyW, s) }
            }
        }
        let fnW = keyW * 1.33
        switch layer {
        case .letters:
            row("qwertyuiop", 0, side)
            row("asdfghjkl", 1, side + px / 2)
            add("shift", nil, nil, .fn, side, 2, fnW, "⇧")
            row("zxcvbnm", 2, side + 1.5 * px)
        case .sym1, .sym2:
            row(layer == .sym1 ? "1234567890" : "[]{}#%^*+=", 0, side)
            row(layer == .sym1 ? "-/:;()$&@\"" : "_\\|~<>€£¥•", 1, side)
            if layer == .sym1 { add("sym2", nil, nil, .fn, side, 2, fnW, "#+=") }
            else { add("sym1", nil, nil, .fn, side, 2, fnW, "123") }
            let x0 = side + fnW + gap
            let w = (W - 2 * side - 2 * fnW - 2 * gap - 4 * gap) / 5
            for (i, c) in ".,?!'".enumerated() { add("p\(c)", nil, String(c), .sym, x0 + Double(i) * (w + gap), 2, w, String(c)) }
        }
        add("del", nil, nil, .fn, W - side - fnW, 2, fnW, "⌫")
        // Bottom row: layer switch, (globe when iOS asks for one), space, comma, return. The comma sits by return, well
        // away from the layer switch (Bill kept hitting 123 when reaching for it); double-space types a full stop, so
        // there's no full-stop key except in fields where double-space doesn't (`dot`). Same as the Android layout.
        let f2 = keyW * 1.3, retW = keyW * 1.9, commaW = keyW * 1.3
        add(layer == .letters ? "123" : "abc", nil, nil, .fn, side, 3, f2, layer == .letters ? "123" : "ABC")
        var spX = side + f2 + gap
        if globe { add("globe", nil, nil, .fn, spX, 3, keyW, "🌐"); spX += keyW + gap }
        let retX = W - side - retW
        var x = retX - gap - commaW
        add(",", nil, ",", .sym, x, 3, commaW, ",")
        if dot { x -= gap + keyW; add(".", nil, ".", .sym, x, 3, keyW, ".") }
        add(" ", " ", " ", .space, spX, 3, x - gap - spX, "space")
        add("ret", nil, nil, .fn, retX, 3, retW, "return")

        self.keys = keys
        var by: [Character: Key] = [:]
        for k in keys { if let c = k.ch { by[c] = k } }
        self.byCh = by
    }

    /// The plain keyboard: each key owns its rectangle plus half the gap around it.
    func standardHit(_ x: Double, _ y: Double) -> Key {
        let r = min(3, max(0, Int(((y - top + rowGap / 2) / py).rounded(.down))))
        var best = keys[0], bd = Double.greatestFiniteMagnitude
        for k in keys where k.row == r {
            let d = max(0, abs(x - k.cx) - k.w / 2)
            if d < bd { bd = d; best = k }
        }
        return best
    }

    private static var cache: [String: Geometry] = [:]
    private static let lock = NSLock()

    static func of(_ W: Double, _ layer: Layer = .letters, globe: Bool = false, dot: Bool = false) -> Geometry {
        let w = W.rounded()
        let key = "\(w)/\(layer.rawValue)/\(globe)/\(dot)"
        lock.lock(); defer { lock.unlock() }
        if let g = cache[key] { return g }
        let g = Geometry(W: w, layer: layer, globe: globe, dot: dot)
        cache[key] = g
        return g
    }

    /// Offset of a tap from a key's centre (wide keys measure x from their centre line).
    static func offset(_ k: Key, _ x: Double, _ y: Double) -> (dx: Double, dy: Double) {
        let ax = x - k.cx
        let s: Double = ax < 0 ? -1 : (ax > 0 ? 1 : 0)
        return (s * max(0, abs(ax) - k.half), y - k.cy)
    }
}
