import Foundation

/// Reads what the keyboard has saved in the shared folder and turns it into things worth showing.
final class Insights: ObservableObject {
    @Published private(set) var saved: Saved?

    func reload() { saved = Store.load(Store.groupFile) }

    /// The keyboard has shared data (Full Access is on and it has been used since).
    var connected: Bool { saved != nil }

    var words: Int { saved?.stats?["words"] ?? 0 }
    var learned: Int { saved?.stats?["learned"] ?? 0 }
    var corrections: Int { saved?.stats?["corrections"] ?? 0 }
    var undos: Int { saved?.stats?["undos"] ?? 0 }
    var personal: [String] { saved?.personal ?? [] }
    /// The change log, newest first.
    var changes: [Change] { (saved?.changes ?? []).reversed() }

    struct Day: Identifiable { let id: String; let date: Date; let words: Int; let clean: Double; let learned: Int }

    /// Per day: share of words typed right first time (no correction needed), for days with at least 5 words.
    var days: [Day] {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return (saved?.days ?? [:]).compactMap { k, d in
            guard d.words >= 5, let date = f.date(from: k) else { return nil }
            let fixed = max(0, d.corrections - d.undos)
            return Day(id: k, date: date, words: d.words, clean: 1 - Double(fixed) / Double(d.words), learned: d.learned)
        }.sorted { $0.date < $1.date }
    }

    /// Words typed right first time, all time.
    var cleanRate: Double? { words >= 5 ? 1 - Double(max(0, corrections - undos)) / Double(words) : nil }
    /// Of autocorrect's changes, the share you kept.
    var autocorrectKept: Double? { corrections >= 3 ? 1 - Double(undos) / Double(corrections) : nil }

    /// Keyboard width the keyboard last ran at (to draw the model at the right size).
    var width: Double { (saved?.width ?? 0) > 0 ? saved!.width! : 390 }

    struct KeyInfo: Identifiable {
        let id: Character
        let taps: Int, errors: Int
        let dx: Double, dy: Double      // learned centre, in key widths / heights from the printed key
        var errorRate: Double { taps > 0 ? Double(errors) / Double(taps) : 0 }
        var drift: Double { (dx * dx + dy * dy).squareRoot() }

        /// "a little low and to the right", or nil when it's spot on.
        var driftWords: String? {
            var parts: [String] = []
            if dy > 0.12 { parts.append("low") } else if dy < -0.12 { parts.append("high") }
            if dx > 0.12 { parts.append("to the right") } else if dx < -0.12 { parts.append("to the left") }
            guard !parts.isEmpty else { return nil }
            return (drift > 0.3 ? "" : "a little ") + parts.joined(separator: " and ")
        }
    }

    /// Every letter: how often it's tapped, how often missed, and where the keyboard has learned you actually hit it.
    var keys: [KeyInfo] {
        guard let s = saved else { return [] }
        let m = TapModel(); m.state = s.model
        let g = Geometry.of(width), p = m.params(g)
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        return letters.enumerated().map { i, c in
            let z = p.z[LetterPairs.index[c]!]
            return KeyInfo(id: c, taps: s.keyTaps?[i] ?? 0, errors: s.keyErrors?[i] ?? 0, dx: z.mx / g.px, dy: z.my / g.py)
        }
    }

    /// Keys you miss most (at least 15 taps), worst first.
    var problemKeys: [KeyInfo] {
        keys.filter { $0.taps >= 15 && $0.errors > 0 }.sorted { $0.errorRate > $1.errorRate }.prefix(5).map { $0 }
    }

    /// Keys whose learned spot has moved noticeably from the printed key, most moved first.
    var adjusted: [KeyInfo] {
        keys.filter { $0.taps >= 5 && $0.driftWords != nil }.sorted { $0.drift > $1.drift }
    }

    /// Recent taps for a letter (offsets in key widths / heights).
    func recent(_ c: Character) -> [Pt] { saved?.recent?[String(c)] ?? [] }

    // Settings the keyboard reads.
    var autocorrect: Bool {
        get { Store.shared?.object(forKey: "autocorrect") as? Bool ?? true }
        set { Store.shared?.set(newValue, forKey: "autocorrect"); objectWillChange.send() }
    }

    /// The keyboard's look (a `Theme` id), read by the keyboard each time it opens.
    var theme: String {
        get { Store.shared?.string(forKey: "theme") ?? Theme.defaultID }
        set { Store.shared?.set(newValue, forKey: "theme"); objectWillChange.send() }
    }

    /// Ask the keyboard to forget what it learned (it does so the next time it opens).
    func requestReset() { Store.shared?.set(Date().timeIntervalSince1970, forKey: "resetRequested") }
}
