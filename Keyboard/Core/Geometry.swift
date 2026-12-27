import Foundation

enum Kind { case letter, space, sym, fn }
enum Layer: String { case letters, sym1, sym2, emoji, numpad }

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
        if layer == .numpad {
            // The number pad, for PINs, codes, card numbers and dates: big keys in a phone-style grid, 0 under 8.
            let cw = (W - 2 * side - 3 * gap) / 4
            let grid: [[(id: String, out: String?, label: String)]] = [
                [("1", "1", "1"), ("2", "2", "2"), ("3", "3", "3"), ("-", "-", "-")],
                [("4", "4", "4"), ("5", "5", "5"), ("6", "6", "6"), ("/", "/", "/")],
                [("7", "7", "7"), ("8", "8", "8"), ("9", "9", "9"), ("del", nil, "⌫")],
                [("abc", nil, "ABC"), ("0", "0", "0"), (".", ".", "."), ("ret", nil, "return")],
            ]
            for (r, row) in grid.enumerated() {
                for (c, k) in row.enumerated() { add(k.id, nil, k.out, k.out == nil ? .fn : .sym, side + Double(c) * (cw + gap), r, cw, k.label) }
            }
            self.keys = keys
            self.byCh = [:]
            return
        }
        let fnW = keyW * 1.33
        switch layer {
        case .letters:
            row("qwertyuiop", 0, side)
            row("asdfghjkl", 1, side + px / 2)
            add("shift", nil, nil, .fn, side, 2, fnW, "⇧")
            row("zxcvbnm", 2, side + 1.5 * px)
        case .sym1, .sym2, .emoji, .numpad:
            row(layer == .sym1 ? "1234567890" : "[]{}#%^*+=", 0, side)
            row(layer == .sym1 ? "-/:;()$&@\"" : "_\\|~<>€£¥•", 1, side)
            if layer == .sym1 { add("sym2", nil, nil, .fn, side, 2, fnW, "#+=") }
            else { add("sym1", nil, nil, .fn, side, 2, fnW, "123") }
            let x0 = side + fnW + gap
            let w = (W - 2 * side - 2 * fnW - 2 * gap - 4 * gap) / 5
            for (i, c) in ".,?!'".enumerated() { add("p\(c)", nil, String(c), .sym, x0 + Double(i) * (w + gap), 2, w, String(c)) }
        }
        add("del", nil, nil, .fn, W - side - fnW, 2, fnW, "⌫")
        // Bottom row: layer switch, (globe when iOS asks for one), space, return. No comma key (Bill kept hitting it by
        // accident and types commas from the 123 page); double-space types a full stop, so there's no full-stop key
        // either, except in fields where double-space doesn't (`dot`). Same as the Android layout.
        let f2 = keyW * 1.3, retW = keyW * 1.9
        add(layer == .letters ? "123" : "abc", nil, nil, .fn, side, 3, f2, layer == .letters ? "123" : "ABC")
        var spX = side + f2 + gap
        if globe { add("globe", nil, nil, .fn, spX, 3, keyW, "🌐"); spX += keyW + gap }
        let retX = W - side - retW
        var x = retX
        if dot { x -= gap + keyW; add(".", nil, ".", .sym, x, 3, keyW, ".") }
        add(" ", " ", " ", .space, spX, 3, x - gap - spX, "space")
        add("ret", nil, nil, .fn, retX, 3, retW, "return")

        self.keys = keys
        var by: [Character: Key] = [:]
        for k in keys { if let c = k.ch { by[c] = k } }
        self.byCh = by
    }

    /// The emoji panel: 4 rows of 8 emoji above a row of ABC, the tabs and delete. Built fresh each time (it changes
    /// with the tab), and the keys' sizes don't depend on the learning model.
    private init(W: Double, emojis: [String], tabs: [String]) {
        self.W = W
        self.layer = .emoji
        let side = 3.0, gap = 6.0, keyH = 42.0, rowGap = 12.0, top = 8.0
        let keyW = (W - 2 * side - 9 * gap) / 10
        let px = keyW + gap, py = keyH + rowGap
        self.keyW = keyW; self.px = px; self.py = py
        self.height = top + 4 * keyH + 3 * rowGap + 8
        var keys: [Key] = []
        func add(_ id: String, _ out: String?, _ kind: Kind, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ row: Int, _ label: String) {
            keys.append(Key(id: id, ch: nil, out: out, kind: kind, x: x, y: y, w: w, h: h, row: row, label: label, half: 0))
        }
        let cw = (W - 2 * side) / 8, chH = (3 * py - rowGap) / 4
        for (i, e) in emojis.prefix(32).enumerated() {
            add("e\(i)", e, .sym, side + Double(i % 8) * cw, top + Double(i / 8) * chH, cw, chH, i / 8, e)
        }
        let f2 = keyW * 1.3, y3 = top + 3 * py
        add("abc", nil, .fn, side, y3, f2, keyH, 4, "ABC")
        let tx = side + f2 + gap, tw = (W - 2 * side - 2 * f2 - 2 * gap) / Double(max(1, tabs.count))
        for (i, t) in tabs.enumerated() { add("tab\(i)", nil, .fn, tx + Double(i) * tw, y3, tw, keyH, 4, t) }
        add("del", nil, .fn, W - side - f2, y3, f2, keyH, 4, "⌫")
        self.keys = keys
        self.byCh = [:]
    }

    /// The emoji panel showing `emojis` (up to 32), with a tab for "recently used" and one per category.
    static func emoji(_ W: Double, _ emojis: [String]) -> Geometry {
        Geometry(W: W.rounded(), emojis: emojis, tabs: [Emoji.recentIcon] + Emoji.tabs.map { $0.icon })
    }

    /// The plain keyboard: each key owns its rectangle plus half the gap around it.
    func standardHit(_ x: Double, _ y: Double) -> Key {
        if layer == .emoji {   // rows of different heights here: the nearest key in both directions
            func d(_ k: Key) -> Double { pow(max(0, abs(x - k.cx) - k.w / 2), 2) + pow(max(0, abs(y - k.cy) - k.h / 2), 2) }
            return keys.min { d($0) < d($1) }!
        }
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
