import Foundation

/// One tap, in points, on a keyboard `w` points wide.
struct Tap { let x: Double, y: Double, w: Double }

/// About 38,600 everyday English words with how common each is (a log share of all words).
final class WordList {
    private(set) var freq: [String: Double] = [:]
    private(set) var byLen: [Int: [String]] = [:]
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
                byLen[s.count, default: []].append(s)
            }
        }
        for (n, list) in byLen { byLen[n] = list.sorted { freq[$0]! > freq[$1]! } }   // common words first
    }

    func has(_ w: String) -> Bool { lock.lock(); defer { lock.unlock() }; return freq[w] != nil }

    /// Words you've chosen to keep: autocorrect leaves them alone and can suggest them.
    func addPersonal(_ w: String) {
        lock.lock(); defer { lock.unlock() }
        guard freq[w] == nil else { return }
        freq[w] = -8
        byLen[w.count, default: []].insert(w, at: 0)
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

    /// Log-density of each tap under each letter's zone (taps x 26), plus column 26: a tap landing anywhere at random.
    static func tapTable(_ taps: [Tap], _ p: Params) -> [[Double]] {
        taps.map { t in
            let g = Geometry.of(t.w)
            var row = [Double](repeating: 0, count: 27)
            for c in 0..<26 {
                let q = p.z[c], o = Geometry.offset(g.byCh[letters[c]]!, t.x, t.y)
                row[c] = -(pow(o.dx - q.mx, 2) / (2 * q.vx) + pow(o.dy - q.my, 2) / (2 * q.vy)) - log(2 * Double.pi * sqrt(q.vx * q.vy))
            }
            row[26] = -log(g.W * g.height)
            return row
        }
    }

    private static var buf: [Double] = []

    static func fitWord(_ T: [[Double]], _ word: String) -> Double {
        let cc = word.utf8.map { Int($0) - 97 }
        let n = T.count, m = cc.count, M = m + 1
        if buf.count < (n + 1) * M { buf = [Double](repeating: 0, count: (n + 1) * M * 2) }
        return buf.withUnsafeMutableBufferPointer { D -> Double in
            for i in 0...n {
                for j in 0...m {
                    if i == 0 && j == 0 { D[0] = 0; continue }
                    var v = -Double.infinity
                    if i > 0 && j > 0 { v = D[(i - 1) * M + j - 1] + T[i - 1][cc[j - 1]] }
                    if j > 0 { v = max(v, D[i * M + j - 1] + skip) }
                    if i > 0 { v = max(v, D[(i - 1) * M + j] + extra + T[i - 1][26]) }
                    if i > 1 && j > 1 { v = max(v, D[(i - 2) * M + j - 2] + T[i - 2][cc[j - 1]] + T[i - 1][cc[j - 2]] + swapCost) }
                    D[i * M + j] = v
                }
            }
            return D[n * M + m]
        }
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
        for row in T { var m = extra + row[26]; for c in 0..<26 where row[c] > m { m = row[c] }; best += m }
        dict.withLock {
            for len in max(1, n - maxEdit)...(n + maxEdit) {
                guard let list = dict.byLen[len] else { continue }
                for w in list {
                    let fr = freqWeight * dict.freq[w]!
                    if out.count >= k && best + fr < out[out.count - 1].1 { break }
                    let s = fitWord(T, w) + fr
                    if out.count < k || s > out[out.count - 1].1 {
                        out.append((w, s)); out.sort { $0.1 > $1.1 }
                        if out.count > k { out.removeLast() }
                    }
                }
            }
        }
        return out.map { $0.0 }
    }

    /// Spellings with apostrophes for words the dictionary stores without them (only where there's no other meaning).
    static let contractions: [String: String] = [
        "dont": "don't", "cant": "can't", "im": "I'm", "ive": "I've", "youre": "you're", "theyre": "they're",
        "isnt": "isn't", "didnt": "didn't", "doesnt": "doesn't", "wasnt": "wasn't", "arent": "aren't",
        "couldnt": "couldn't", "wouldnt": "wouldn't", "shouldnt": "shouldn't", "havent": "haven't",
        "hasnt": "hasn't", "youll": "you'll", "thats": "that's", "whats": "what's", "i": "I",
    ]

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
    static func far(_ t: Tap, _ ch: Character) -> Bool {
        let g = Geometry.of(t.w), o = Geometry.offset(g.byCh[ch]!, t.x, t.y)
        return hypot(o.dx / g.px, o.dy / g.py) > 2.2
    }
}
