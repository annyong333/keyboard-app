import Foundation

/// The words heard so far. Apple's on-device recogniser sends the whole text again each time it hears more, but after
/// a pause it can start over from nothing, which would lose everything said before the pause. This notices that and
/// keeps the earlier part.
struct DictationText {
    private var done = ""        // parts the recogniser has moved on from
    private var current = ""     // the part it's still working on
    private var paused = false   // it said the part is finished, so the next text may be a new part

    var text: String { [done, current].filter { !$0.isEmpty }.joined(separator: " ") }

    mutating func heard(_ new: String, partFinished: Bool = false) {
        let new = new.trimmingCharacters(in: .whitespacesAndNewlines)
        if !new.isEmpty {
            if startsOver(new) { commit() }
            current = new
            paused = false
        }
        if partFinished { paused = true }
    }

    /// The recogniser is being restarted: what it has heard is settled.
    mutating func commit() { done = text; current = ""; paused = false }

    private func startsOver(_ new: String) -> Bool {
        let a = Self.words(current), b = Self.words(new)
        guard let a0 = a.first, let b0 = b.first else { return false }
        if paused { return a0 != b0 || b.count < a.count }
        return a0 != b0 && b.count * 2 <= a.count
    }

    private static func words(_ s: String) -> [String] {
        s.lowercased().split(separator: " ").map { $0.filter { $0.isLetter || $0.isNumber } }.filter { !$0.isEmpty }
    }

    /// What to type for `heard`, given the text either side of the cursor: a space before it if it needs one, a small
    /// first letter mid-sentence (the recogniser always starts with a capital), and a space after. `isName` says
    /// whether a word keeps its capital anyway.
    static func typed(_ heard: String, before: String, after: String, isName: (String) -> Bool) -> String {
        var s = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "" }
        let lead = before.trimmingCharacters(in: .whitespaces)
        if let last = lead.last, !".!?\n".contains(last) {
            let first = String(s.prefix { !$0.isWhitespace }), word = first.filter { $0.isLetter }
            // "iPhone", "NFL" and "I'll" keep their capitals too.
            let plain = first.dropFirst().allSatisfy { !$0.isUppercase } && first != "I" && !first.hasPrefix("I'") && !first.hasPrefix("I’")
            if plain && !isName(word) { s = s.prefix(1).lowercased() + s.dropFirst() }
        }
        if let c = before.last, !c.isWhitespace, !"([{\"“‘/@#".contains(c) { s = " " + s }
        if after.first?.isWhitespace != true { s += " " }
        return s
    }
}
