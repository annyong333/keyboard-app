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
        for (w, lp) in Contractions.frequency.merging(Slang.frequency, uniquingKeysWith: max)
            where (freq[w] ?? -.infinity) < lp {   // apostrophe words and slang: realistic counts
            let n = w.utf8.count
            byLen[n, default: []].removeAll { $0.word == w }
            byLen[n, default: []].append(Entry(word: w, codes: w.utf8.map { $0 &- 97 }, lp: lp))
            freq[w] = lp
        }
        for (n, list) in byLen { byLen[n] = list.sorted { $0.lp > $1.lp } }   // common words first
    }

    func has(_ w: String) -> Bool { lock.lock(); defer { lock.unlock() }; return freq[w] != nil }

    /// How common a word is in the dictionary itself (nil if it's not there, or only there because you added it).
    func commonness(_ w: String) -> Double? { lock.lock(); defer { lock.unlock() }; return added.contains(w) ? nil : freq[w] }
    private var added = Set<String>()

    /// Words you've chosen to keep: autocorrect leaves them alone and can suggest them. One that looks like a slip
    /// kept by mistake ("housbehold") is left alone too, but never suggested or used as a fix. `trusted` skips that
    /// check, for names from your contacts.
    func addPersonal(_ w: String, trusted: Bool = false) {
        let slip = !trusted && looksLikeSlip(w)
        lock.lock(); defer { lock.unlock() }
        guard freq[w] == nil else { return }
        freq[w] = -8
        added.insert(w)
        if slip { return }
        byLen[w.utf8.count, default: []].insert(Entry(word: w, codes: w.utf8.map { $0 &- 97 }, lp: -8), at: 0)
    }

    /// A long word one letter away (wrong, missing, extra or swapped) from a real dictionary word. Short words are
    /// let off, since real names often look like that ("mathys" and "maths"). Same rule on Android.
    func looksLikeSlip(_ w: String) -> Bool {
        let cs = Array(w)
        if cs.count < 8 || Autocorrect.isInflected(w, self) { return false }
        lock.lock(); defer { lock.unlock() }
        func real(_ s: [Character]) -> Bool { let t = String(s); return freq[t] != nil && !added.contains(t) }
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        for i in 0...cs.count {
            var s = cs
            if i < cs.count { s.remove(at: i); if real(s) { return true } }
            if i + 1 < cs.count { s = cs; s.swapAt(i, i + 1); if real(s) { return true } }
            for c in letters {
                s = cs; s.insert(c, at: i); if real(s) { return true }
                if i < cs.count { s = cs; s[i] = c; if real(s) { return true } }
            }
        }
        return false
    }

    /// Takes back a word added with `addPersonal` (never a real dictionary word).
    func removePersonal(_ w: String) {
        lock.lock(); defer { lock.unlock() }
        guard freq[w] == -8 else { return }
        freq[w] = nil
        added.remove(w)
        byLen[w.utf8.count]?.removeAll { $0.word == w }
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
        scored(dict, taps, p, k: k).map { $0.0 }
    }

    /// Score of the word exactly as typed: how well the taps fit its letters, plus how common it is.
    static func literal(_ dict: WordList, _ taps: [Tap], _ p: Params, _ typed: String) -> Double {
        let T = tapTable(taps, p), n = taps.count
        let codes = typed.utf8.map { $0 &- 97 }
        let D = UnsafeMutablePointer<Double>.allocate(capacity: (n + 1) * (codes.count + 1))
        defer { D.deallocate() }
        let fitted = T.withUnsafeBufferPointer { Tp in codes.withUnsafeBufferPointer { fit(Tp.baseAddress!, n, $0, D) } }
        return fitted + (dict.withLock { dict.freq[typed] } ?? -16)
    }

    /// How much better (log-probability) another word must fit than a dictionary word you typed exactly before
    /// autocorrect swaps it. Measured with the Android Harness test: cuts the real words wrongly swapped ("bold" →
    /// "hold") by more than half and costs no typo fixes. Same value on Android.
    static let dictMargin = 3.0
    /// For a word the dictionary doesn't know: leave it when even the best fix fits the taps far worse than the
    /// word as typed ("smashburger" isn't a mistyped "hamburger"). Same value on Android.
    static let unknownMargin = -8.0

    /// A last letter held for effect ("sooo", "yesss", "nooo"), or laughter ("hahaha", "hehe"). Left as typed.
    static func isStretched(_ w: String) -> Bool {
        w.range(of: "(.)\\1\\1$", options: .regularExpression) != nil ||
            (w.count >= 4 && w.range(of: "^(?:ha|he|ah|lo)+[hl]?$", options: .regularExpression) != nil)
    }

    /// Missing space: a word the dictionary doesn't know that is two common words run together ("inthe"). Each part
    /// must be at least this common, and the pair together this common; the split also costs this much against a
    /// one-word fix, since a missed space is rarer than a missed key. Same values on Android.
    static let splitPart = -9.0
    static let splitPair = -13.0
    static let splitCost = 3.0
    /// A fix that makes a common pair with the word before ("new tear" → "new year", see Contractions.pairs) gets this
    /// much extra. A real word still needs the usual margin, so only a tap near the other key tips it.
    static let pairExtra = 4.0
    /// Space hit instead of a letter on the bottom row: the keys just above the space bar.
    private static let aboveSpace = Array("cvbnm")
    /// A joined word must be at least this common ("and", not some rare word that happens to fit).
    static let joinMin = -9.0

    /// Extra score for a candidate after `prev`: `pairExtra` when they're a common pair.
    static func pairBonus(prev: String?) -> (String) -> Double {
        { w in prev.flatMap { Contractions.pairs[$0] }?.contains(w) == true ? pairExtra : 0 }
    }

    /// Best way to read `w` as two words ("inthe" → "in" and "the") with their combined score, or nil. One-letter
    /// parts are only "a" and "i".
    static func split(_ dict: WordList, _ w: String) -> (String, String, Double)? {
        let cs = Array(w)
        return dict.withLock {
            var best: (String, String, Double)?
            for i in 1..<max(1, cs.count) {
                let a = String(cs[..<i]), b = String(cs[i...])
                if (a.count == 1 && a != "a" && a != "i") || (b.count == 1 && b != "a" && b != "i") { continue }
                guard let fa = dict.freq[a], let fb = dict.freq[b], fa >= splitPart, fb >= splitPart, fa + fb >= splitPair else { continue }
                if best == nil || fa + fb > best!.2 { best = (a, b, fa + fb) }
            }
            return best
        }
    }

    /// A word you typed as a lone letter or a non-word is a real word on its own (one letter: only "a" and "i").
    static func isWord(_ dict: WordList, _ w: String) -> Bool { w.count == 1 ? w == "a" || w == "i" : dict.has(w) }

    /// Space tapped for the letter above it: the two pieces either side ("a" and "d") with c, v, b, n or m between
    /// them make a common word ("and"). Only when at least one piece isn't a word by itself. Nil if none.
    static func join(_ dict: WordList, _ a: String, _ b: String) -> String? {
        if a.isEmpty || b.isEmpty || (isWord(dict, a) && isWord(dict, b)) { return nil }
        return dict.withLock {
            aboveSpace.map { a + String($0) + b }.compactMap { w in dict.freq[w].map { (w, $0) } }
                .filter { $0.1 >= joinMin }.max { $0.1 < $1.1 }?.0
        }
    }

    /// What autocorrect turns a finished word into (a lowercase dictionary word, or two of them with a space when you
    /// missed one: "in the"), or nil to leave it as typed.
    /// The one place this is decided: the keyboard and its suggestion bar both ask here. `typed` is as shown
    /// (with capitals); `byHand` means you pressed shift for its first letter yourself, so it's likely a name.
    /// `bonus` gives extra score to a candidate for the word before it (`pairBonus`); `penalty` gives, for a candidate
    /// fix, extra margin learned from your undos (see Habits). Both zero by default.
    static func correction(_ dict: WordList, _ taps: [Tap], _ p: Params, typed: String, byHand: Bool,
                           bonus: (String) -> Double = { _ in 0 },
                           penalty: (String) -> Double = { _ in 0 }) -> String? {
        let w = typed.lowercased()
        guard w.count >= 2, taps.count == w.count, w.allSatisfy({ $0 >= "a" && $0 <= "z" }) else { return nil }   // "d" isn't a mistyped "do"
        let capped = byHand && typed.first?.isUppercase == true            // "Zoe", "OK": capitalised on purpose
        if isStretched(w) || isInflected(w, dict) { return nil }
        let known = dict.has(w)
        // A few candidates, so a common pair with the word before can lift one that fits a little worse to the top.
        let best = scored(dict, taps, p, k: 4).map { ($0.0, $0.1 + bonus($0.0)) }.max { $0.1 < $1.1 }
        // Two words run together, read exactly as typed: wins when it scores at least as well as any one-word fix.
        if !known, !capped, let sp = split(dict, w) {
            let typedFit = literal(dict, taps, p, w) - (dict.withLock { dict.freq[w] } ?? -16)
            if best == nil || typedFit + sp.2 - splitCost >= best!.1 { return sp.0 + " " + sp.1 }
        }
        guard let best, best.0 != w else { return nil }
        if capped && Contractions.capitalized[best.0] == nil { return nil }  // ...unless the fix is too ("Saturdat")
        // A real word you typed exactly is kept unless another fits clearly better; an unknown word unless the fix
        // fits at least passably ("smashburger" stays). Once you've undone this change (see Habits), the fix must
        // beat what you typed by the penalty's margin.
        let pen = penalty(best.0)
        let margin = pen > 0 ? (known ? dictMargin : 0) + pen : (known ? dictMargin : unknownMargin)
        if best.1 - (literal(dict, taps, p, w) + bonus(w)) < margin { return nil }
        return best.0
    }

    /// Best few dictionary words for a run of taps with their scores, best first.
    static func scored(_ dict: WordList, _ taps: [Tap], _ p: Params, k: Int = 3) -> [(String, Double)] {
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
        return out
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
        guard let c = before.last else { return false }
        if c == "'" || c == "’" {
            guard let p = before.dropLast().last else { return false }
            return p.isLetter || p.isNumber
        }
        // Glued to a letter, number or the inside of an address or tag: "1st", "gmail.com", "@sam", "#tbt", "and/or".
        return c.isLetter || c.isNumber || "@._/#\\".contains(c)
    }

    /// Endings that turn a word into another real word ("autocorrect" → "autocorrected").
    private static let endings = ["s", "es", "d", "ed", "ing", "er", "ers", "ly"]

    /// A word the dictionary doesn't have, but that is one it does have (or one you've kept) plus a common ending:
    /// it's a real word, so autocorrect leaves it alone rather than cutting it back to the shorter word.
    static func isInflected(_ word: String, _ dict: WordList) -> Bool {
        let w = word.lowercased()
        guard w.count >= 5, w.allSatisfy({ $0 >= "a" && $0 <= "z" }), !dict.has(w) else { return false }
        // Only spellings English actually uses, so typos like "pading", "mathes" or "tickking" still get fixed.
        for e in endings where w.hasSuffix(e) {
            let stem = String(w.dropLast(e.count))
            let cut = String(stem.dropLast())
            let ok: Bool
            switch e {
            case "s": ok = !stem.hasSuffix("s") && dict.has(stem)                                            // "emojis"
            case "es": ok = (stem.range(of: "(s|x|z|ch|sh|[^aeiou]o)$", options: .regularExpression) != nil && dict.has(stem))   // "matches"
                || (stem.hasSuffix("i") && dict.has(cut + "y"))                                              // "tries"
            case "d": ok = stem.hasSuffix("e") && dict.has(stem)                                             // "facetimed"
            case "ly": ok = dict.has(stem)
            default: ok = (dict.has(stem) && !doubles(stem))                                                 // "zoomed", not "pading"
                || (e != "ed" && dict.has(stem + "e"))                                                       // "vibing"
                || (stem.count >= 3 && stem.last == cut.last && doubles(cut) && dict.has(cut))               // "stopped"
                || (e != "ing" && stem.hasSuffix("i") && dict.has(cut + "y"))                                // "tried"
            }
            if ok { return true }
        }
        return false
    }

    /// One syllable ending consonant-vowel-consonant ("pad", "stop"): English doubles its last letter before -ed/-ing/-er.
    private static func doubles(_ s: String) -> Bool {
        let c = Array(s)
        guard c.count >= 3 else { return false }
        let vowels: Set<Character> = ["a", "e", "i", "o", "u"]
        var runs = 0, inRun = false
        for ch in c { let v = vowels.contains(ch); if v && !inRun { runs += 1 }; inRun = v }
        let a = c[c.count - 3], b = c[c.count - 2], l = c[c.count - 1]
        return runs == 1 && !vowels.contains(a) && vowels.contains(b) && !vowels.contains(l) && !"wxy".contains(l)
    }

    static func far(_ t: Tap, _ ch: Character) -> Bool {
        let g = Geometry.of(t.w), o = Geometry.offset(g.byCh[ch]!, t.x, t.y)
        return hypot(o.dx / g.px, o.dy / g.py) > 2.2
    }
}
