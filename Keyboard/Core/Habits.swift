import Foundation

/// What autocorrect has learned from your reactions to its changes. Each change ("bold" → "hold") keeps a tally of
/// times you undid it and times you kept it, once overall and once for the word before it ("in bold" vs "on hold").
/// Undos in the same context count most. Tallies fade (half-life `halfLifeDays` days), so old reactions matter less.
/// Weighed evidence, not a ban: one undo elsewhere makes the change a bit harder; repeated undos, especially after the
/// same word, stop it; keeping it pushes back the other way. Same rules on Android (Habits.kt).
struct Habits: Codable {
    struct Tally: Codable { var undone = 0.0, kept = 0.0, day = 0 }

    var tallies: [String: Tally] = [:]

    static let halfLifeDays = 60.0
    /// Score points (log-likelihood) of extra margin per unit of evidence against a change.
    static let points = 2.5
    private static let maxEntries = 2000

    static func today(_ d: Date = Date()) -> Int { Int((d.timeIntervalSince1970 / 86_400).rounded(.down)) }
    private static func global(_ typed: String, _ fix: String) -> String { "\(typed)>\(fix)" }
    private static func inContext(_ prev: String?, _ typed: String, _ fix: String) -> String { "\(prev ?? "^")|\(typed)>\(fix)" }

    private func faded(_ t: Tally, _ today: Int) -> Tally {
        let f = pow(0.5, Double(max(0, today - t.day)) / Self.halfLifeDays)
        return Tally(undone: t.undone * f, kept: t.kept * f, day: today)
    }

    private mutating func add(_ key: String, _ today: Int, undone: Double, kept: Double) {
        var t = tallies[key].map { faded($0, today) } ?? Tally(day: today)
        t.undone += undone; t.kept += kept
        tallies[key] = t
        if tallies.count > Self.maxEntries {
            // Forget the weakest half.
            let keep = tallies.sorted { a, b in
                let fa = faded(a.value, today), fb = faded(b.value, today)
                return fa.undone + fa.kept > fb.undone + fb.kept
            }.prefix(Self.maxEntries / 2)
            tallies = Dictionary(uniqueKeysWithValues: keep.map { ($0.key, $0.value) })
        }
    }

    /// You undid autocorrect changing `typed` to `fix` after the word `prev` (nil at the start of a sentence).
    mutating func undone(prev: String?, typed: String, fix: String, today: Int = Habits.today()) {
        add(Self.global(typed, fix), today, undone: 1, kept: 0); add(Self.inContext(prev, typed, fix), today, undone: 1, kept: 0)
    }

    /// You kept autocorrect's change of `typed` to `fix`.
    mutating func kept(prev: String?, typed: String, fix: String, today: Int = Habits.today()) {
        add(Self.global(typed, fix), today, undone: 0, kept: 1); add(Self.inContext(prev, typed, fix), today, undone: 0, kept: 1)
    }

    /// How strongly your past reactions argue against changing `typed` to `fix` here: 0 = no objection.
    func evidence(prev: String?, typed: String, fix: String, today: Int = Habits.today()) -> Double {
        let g = tallies[Self.global(typed, fix)].map { faded($0, today) }
        let c = tallies[Self.inContext(prev, typed, fix)].map { faded($0, today) }
        let here = c.map { max(0, $0.undone - $0.kept) } ?? 0
        let overall = g.map { max(0, $0.undone - 0.5 * $0.kept) } ?? 0
        return 2 * here + overall
    }

    /// Extra score margin autocorrect needs before making this change (long-faded reactions no longer count).
    func penalty(prev: String?, typed: String, fix: String) -> Double {
        let e = evidence(prev: prev, typed: typed, fix: fix)
        return e < 0.25 ? 0 : Self.points * e
    }
}

/// One entry in the change log shown on the Progress tab: what you typed, what it became, and what was learned.
struct Change: Codable, Identifiable {
    let id: Int
    let time: Date
    let prev: String?
    let typed: String
    var shown: String
    /// "autocorrect", "suggestion" (you picked it from the bar) or "you" (you fixed it with backspace).
    let how: String
    var undone = false
    var learned = 0
    /// Letters you fixed by hand, like "f→g".
    var fixes = ""
    var note = ""

    /// The entry in words: "becuse → because" and "Autocorrect after “so” · Dec 17, 3:41 PM · learned 6 taps".
    var title: String { (typed == shown ? shown : "\(typed) → \(shown)") + (undone ? "  (undone)" : "") }
    var detail: String {
        let who = how == "autocorrect" ? "Autocorrect" : how == "suggestion" ? "You picked it from the suggestions" : "You fixed it"
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "MMM d, h:mm a"
        var parts = [who + (prev.map { " after “\($0)”" } ?? ""), f.string(from: time)]
        if !fixes.isEmpty { parts.append("letters fixed: \(fixes)") }
        if learned > 0 { parts.append("learned \(learned) tap\(learned == 1 ? "" : "s")") }
        return parts.joined(separator: " · ") + (note.isEmpty ? "" : "\n\(note)")
    }
}
