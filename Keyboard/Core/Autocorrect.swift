import Foundation

/// One tap, in points, on a keyboard `w` points wide.
struct Tap { let x: Double, y: Double, w: Double }

/// One dictionary word, kept ready for fast scoring: its letters as 0-25 and how common it is.
struct Entry { let word: String; let codes: [UInt8]; let lp: Double }

/// About 38,600 everyday English words with how common each is (a log share of all words).
final class WordList {
    private(set) var freq: [String: Double] = [:]
    private(set) var byLen: [Int: [Entry]] = [:]
    private let lock = NSLock()

    init(json: Data) throws {
        guard let groups = try JSONSerialization.jsonObject(with: json) as? [String: String] else {
            throw NSError(domain: "TapKeyboard", code: 1)
        }
        freq.reserveCapacity(40_000)
        for (k, words) in groups {
            guard let lp = Double(k) else { continue }
            for w in words.split(separator: " ") {
                let s = String(w)
                freq[s] = lp
                byLen[s.utf8.count, default: []].append(Entry(word: s, codes: s.utf8.map { $0 &- 97 }, lp: lp))
            }
        }
        for (w, lp) in Contractions.frequency where (freq[w] ?? -.infinity) < lp {   // apostrophe words: realistic counts
            let n = w.utf8.count
            byLen[n, default: []].removeAll { $0.word == w }
            byLen[n, default: []].append(Entry(word: w, codes: w.utf8.map { $0 &- 97 }, lp: lp))
            freq[w] = lp
        }
        for (n, list) in byLen { byLen[n] = list.sorted { $0.lp > $1.lp } }   // common words first
    }

    func has(_ w: String) -> Bool { lock.lock(); defer { lock.unlock() }; return freq[w] != nil }

    /// Words you've chosen to keep: autocorrect leaves them alone and can suggest them.
    func addPersonal(_ w: String) {
        lock.lock(); defer { lock.unlock() }
        guard freq[w] == nil else { return }
        freq[w] = -8
        byLen[w.utf8.count, default: []].insert(Entry(word: w, codes: w.utf8.map { $0 &- 97 }, lp: -8), at: 0)
    }

    func withLock<T>(_ body: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return body() }
}

/// When you finish a word, every dictionary word of a similar length is scored by how well your taps fit its letters
/// (using the same key zones as the keyboard) plus how common the word is. Skipped letters, stray extra taps and two
/// swapped letters are allowed, each at a cost. A straight port of the web lab's noisy-channel autocorrect.
enum Autocorrect {
    private static let skip = log(0.01), extra = log(0.01), swapCost = log(0.01)
    private static let freqWeight = 1.0
    private static let maxEdit = 2
    private static let letters: [Character] = Array("abcdefghijklmnopqrstuvwxyz")

    /// Log-density of each tap under each letter's zone, flattened: row i holds 27 values, the last being
    /// a tap landing anywhere at random.
    static func tapTable(_ taps: [Tap], _ p: Params) -> [Double] {
        var T = [Double](repeating: 0, count: taps.count * 27)
        for (i, t) in taps.enumerated() {
            let g = Geometry.of(t.w)
            for c in 0..<26 {
                let q = p.z[c], o = Geometry.offset(g.byCh[letters[c]]!, t.x, t.y)
                T[i * 27 + c] = -(pow(o.dx - q.mx, 2) / (2 * q.vx) + pow(o.dy - q.my, 2) / (2 * q.vy)) - log(2 * Double.pi * sqrt(q.vx * q.vy))
            }
            T[i * 27 + 26] = -log(g.W * g.height)
        }
        return T
    }

    /// Best way to line the taps up with the word's letters (log-probability). D is scratch space.
    @inline(__always)
    private static func fit(_ T: UnsafePointer<Double>, _ n: Int, _ cc: UnsafeBufferPointer<UInt8>, _ D: UnsafeMutablePointer<Double>) -> Double {
        let m = cc.count, M = m + 1
        for i in 0...n {
            for j in 0...m {
                if i == 0 && j == 0 { D[0] = 0; continue }
                var v = -Double.infinity
                if i > 0 && j > 0 { v = D[(i - 1) * M + j - 1] + T[(i - 1) * 27 + Int(cc[j - 1])] }
                if j > 0 { let u = D[i * M + j - 1] + skip; if u > v { v = u } }
                if i > 0 { let u = D[(i - 1) * M + j] + extra + T[(i - 1) * 27 + 26]; if u > v { v = u } }
                if i > 1 && j > 1 {
                    let u = D[(i - 2) * M + j - 2] + T[(i - 2) * 27 + Int(cc[j - 1])] + T[(i - 1) * 27 + Int(cc[j - 2])] + swapCost
                    if u > v { v = u }
                }
                D[i * M + j] = v
            }
        }
        return D[n * M + m]
    }

    /// Best few dictionary words for a run of taps, best first.
    static func suggest(_ dict: WordList, _ taps: [Tap], _ p: Params, k: Int = 3) -> [String] {
        guard !taps.isEmpty else { return [] }
        let T = tapTable(taps, p)
        let n = taps.count
        var out: [(String, Double)] = []
        // No word can fit better than every tap landing on its best letter: once even that plus a word's
        // frequency can't beat the k-th best so far, rarer words of that length are skipped.
        var best = 0.0
        for i in 0..<n { var m = extra + T[i * 27 + 26]; for c in 0..<26 where T[i * 27 + c] > m { m = T[i * 27 + c] }; best += m }
        let D = UnsafeMutablePointer<Double>.allocate(capacity: (n + 1) * (n + maxEdit + 1))
        defer { D.deallocate() }
        T.withUnsafeBufferPointer { Tp in
            dict.withLock {
                for len in max(1, n - maxEdit)...(n + maxEdit) {
                    guard let list = dict.byLen[len] else { continue }
                    for e in list {
                        let fr = freqWeight * e.lp
                        if out.count >= k && best + fr < out[out.count - 1].1 { break }
                        let s = e.codes.withUnsafeBufferPointer { fit(Tp.baseAddress!, n, $0, D) } + fr
                        if out.count < k || s > out[out.count - 1].1 {
                            out.append((e.word, s)); out.sort { $0.1 > $1.1 }
                            if out.count > k { out.removeLast() }
                        }
                    }
                }
            }
        }
        return out.map { $0.0 }
    }


    // MARK: lining up a finished word's taps with its letters (for learning)

    private static let skipCost: [Double] = [0, 4, 9, 15]
    private static let extraCost = 7.0

    private static func fitCost(_ g: Geometry, _ ch: Character, _ t: Tap) -> Double {
        let o = Geometry.offset(g.byCh[ch]!, t.x, t.y)
        let sx = 0.5 * g.px, sy = 0.55 * g.py
        return 0.5 * (pow(o.dx / sx, 2) + pow(o.dy / sy, 2))
    }

    /// For each tap, the index of the letter in `word` it was aimed at, or -1 for a stray tap. Uses plain key positions.
    static func align(_ word: String, _ taps: [Tap]) -> [Int] {
        let wc = Array(word), L = wc.count, n = taps.count
        var dp = [Double](repeating: .infinity, count: L + 1); dp[0] = 0
        var backFrom = [[Int]](repeating: [Int](repeating: -1, count: L + 1), count: n)
        var backQ = backFrom
        for i in 0..<n {
            let t = taps[i], g = Geometry.of(t.w)
            var nd = [Double](repeating: .infinity, count: L + 1)
            for pp in 0...L {
                let c0 = dp[pp]
                if c0 == .infinity { continue }
                if c0 + extraCost < nd[pp] { nd[pp] = c0 + extraCost; backFrom[i][pp] = pp; backQ[i][pp] = -1 }
                for s in 0..<skipCost.count {
                    let q = pp + s
                    if q >= L { break }
                    let c = c0 + skipCost[s] + fitCost(g, wc[q], t)
                    if c < nd[q + 1] { nd[q + 1] = c; backFrom[i][q + 1] = pp; backQ[i][q + 1] = q }
                }
            }
            dp = nd
        }
        var cur = 0, bc = Double.infinity
        for pp in 0...L where dp[pp] < bc { bc = dp[pp]; cur = pp }
        var pos = [Int](repeating: -1, count: n)
        for i in stride(from: n - 1, through: 0, by: -1) { pos[i] = backQ[i][cur]; cur = backFrom[i][cur] }
        return pos
    }

    /// True when a tap is clearly aimed somewhere else (more than ~2 keys away): such taps teach nothing.
    /// The word being started is glued to the text before it ("1" then "st", or the rest of a word the keyboard lost
    /// track of), so it's only part of a word: autocorrect leaves it alone, or "1st" would become "1sit".
    /// After an apostrophe that follows a letter ("I'" then "ll") it's the end of a contraction, so it counts too.
    static func continuesWord(_ before: String) -> Bool {
        guard var c = before.last else { return false }
        if c == "'" || c == "’" {
            guard let p = before.dropLast().last else { return false }
            c = p
        }
        return c.isLetter || c.isNumber
    }

    /// Endings that turn a word into another real word ("autocorrect" → "autocorrected").
    private static let endings = ["s", "es", "d", "ed", "ing", "er", "ers", "ly"]

    /// A word the dictionary doesn't have, but that is one it does have (or one you've kept) plus a common ending:
    /// it's a real word, so autocorrect leaves it alone rather than cutting it back to the shorter word.
    static func isInflected(_ word: String, _ dict: WordList) -> Bool {
        let w = word.lowercased()
        guard w.count >= 6, w.allSatisfy({ $0 >= "a" && $0 <= "z" }), !dict.has(w) else { return false }
        for e in endings where w.hasSuffix(e) {
            let stem = String(w.dropLast(e.count))
            if e == "d" && !stem.hasSuffix("e") { continue }                 // "used", but not "thed"
            if dict.has(stem) { return true }
            if ["ed", "ing", "er", "ers"].contains(e) {
                if dict.has(stem + "e") { return true }                      // "making" → "make"
                if let l = stem.last, stem.dropLast().last == l, dict.has(String(stem.dropLast())) { return true }   // "stopped" → "stop"
            }
            if (e == "ed" || e == "es" || e == "er"), stem.hasSuffix("i"), dict.has(stem.dropLast() + "y") { return true }   // "tried" → "try"
        }
        return false
    }

    static func far(_ t: Tap, _ ch: Character) -> Bool {
        let g = Geometry.of(t.w), o = Geometry.offset(g.byCh[ch]!, t.x, t.y)
        return hypot(o.dx / g.px, o.dy / g.py) > 2.2
    }
}
