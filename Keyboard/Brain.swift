import Foundation

/// Everything the keyboard knows about you. With Full Access on, it's saved in the folder the keyboard shares with the
/// Thumbprint app, so the app can show your progress; without it, in the keyboard's own private folder. Either way it
/// stays on this phone: Thumbprint has no internet code at all.
final class Brain {
    static let shared = Brain()

    let model = TapModel()
    private(set) var dict: WordList?
    private(set) var personal: [String] = []
    private var kept: [String: Int] = [:]
    private var stats: [String: Int] = [:]
    private var days: [String: DayStats] = [:]
    private var recent: [String: [Pt]] = [:]
    private var keyTaps = [Int](repeating: 0, count: 26)
    private var keyErrors = [Int](repeating: 0, count: 26)
    var width = 0.0
    private var unsaved = 0
    private var lastReset = 0.0
    /// What autocorrect has learned from the changes you undid or kept, by context.
    var habits = Habits()
    /// The change log for the Progress tab, oldest first; only the last `logSize` are kept.
    private(set) var changes: [Change] = []
    static let logSize = 200
    /// True once a save to the shared folder has worked, meaning Full Access is on and the app can see the data.
    private(set) var sharing = false

    private static let recentPerKey = 60

    private var localFile: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(Store.fileName)
    }

    private init() {
        // Use whichever copy is newer: the shared one (Full Access) or the private one.
        let shared = Store.load(Store.groupFile), local = Store.load(localFile)
        let s = [shared, local].compactMap { $0 }.max { ($0.savedAt ?? .distantPast) < ($1.savedAt ?? .distantPast) }
        if let s {
            model.state = s.model; personal = s.personal.filter { !Contractions.fragments.contains($0) }; kept = s.kept
            stats = s.stats ?? [:]; days = s.days ?? [:]; recent = s.recent ?? [:]
            if let t = s.keyTaps, t.count == 26 { keyTaps = t }
            if let e = s.keyErrors, e.count == 26 { keyErrors = e }
            width = s.width ?? 0
            habits = s.habits ?? Habits(); changes = s.changes ?? []
        }
        // Counts from before the dashboard lived in the keyboard's own settings: bring them across once.
        let old = UserDefaults.standard
        for k in ["words", "corrections", "undos", "learned"] where stats[k] == nil && old.integer(forKey: k) > 0 {
            stats[k] = old.integer(forKey: k)
        }
        lastReset = old.double(forKey: "lastReset")
        let words = personal
        DispatchQueue.global(qos: .userInitiated).async {
            guard let url = Bundle(for: Brain.self).url(forResource: "dictionary", withExtension: "json"),
                  let data = try? Data(contentsOf: url), let d = try? WordList(json: data) else { return }
            for w in words { d.addPersonal(w) }
            DispatchQueue.main.async { for w in self.lexicon { d.addPersonal(w, trusted: true) }; self.dict = d; self.refreshContactNames() }
        }
    }

    /// Autocorrect on or off: set from the app (shared settings), defaulting to on.
    var autocorrect: Bool { Store.shared?.object(forKey: "autocorrect") as? Bool ?? true }

    /// The app asks for "forget what you learned" by stamping a time; the keyboard does it the next time it opens.
    func checkReset() {
        guard let t = Store.shared?.double(forKey: "resetRequested"), t > lastReset else { return }
        lastReset = t; UserDefaults.standard.set(t, forKey: "lastReset")
        model.reset(); stats = [:]; days = [:]; recent = [:]
        keyTaps = [Int](repeating: 0, count: 26); keyErrors = keyTaps
        habits = Habits(); changes = []
        save()
    }

    func count(_ name: String, by n: Int = 1) {
        stats[name, default: 0] += n
        let k = Store.dayKey()
        var d = days[k] ?? DayStats()
        switch name {
        case "words": d.words += n
        case "corrections": d.corrections += n
        case "undos": d.undos += n
        case "learned": d.learned += n
        default: break
        }
        days[k] = d
    }
    func stat(_ name: String) -> Int { stats[name] ?? 0 }

    /// You kept this word (undid a correction, or tapped it in quotes): it joins your dictionary straight away.
    /// Bill: names like "Mathys" aren't English words, so leaving them alone everywhere costs next to nothing.
    func keptWord(_ w: String) {
        guard w.count >= 2, !Contractions.fragments.contains(w), w.allSatisfy({ $0 >= "a" && $0 <= "z" }), dict?.has(w) != true else { return }
        kept[w] = nil
        if !personal.contains(w) { personal.append(w) }
        dict?.addPersonal(w)
        changed()
    }

    /// You fixed a word from your dictionary by hand (it was a slip you'd kept by mistake): take it back out.
    func forgetWord(_ w: String) {
        guard let i = personal.firstIndex(of: w) else { return }
        personal.remove(at: i)
        dict?.removePersonal(w)
        changed()
    }

    /// Names from your contacts and your text shortcuts (Apple's "supplementary lexicon"): known words, so autocorrect
    /// leaves them alone. Not saved, and not listed as learned; they're fetched again each time the keyboard opens.
    private var lexicon = Set<String>()
    func addLexicon(_ words: [String], names: [String] = []) {
        for w in words where w.count >= 2 && w.allSatisfy({ $0 >= "a" && $0 <= "z" }) { lexicon.insert(w); dict?.addPersonal(w, trusted: true) }
        for n in names where n.count >= 2 && n.first!.isUppercase && n.dropFirst().allSatisfy({ $0.isLowercase }) {
            let w = n.lowercased()
            if w.allSatisfy({ $0 >= "a" && $0 <= "z" }) { contactSpelling[w] = n }
        }
        refreshContactNames()
    }

    /// Names in your contacts that get capitalised wherever you type them ("helen" → "Helen"), unless they're also
    /// everyday words ("Bill", "Hope"). Worked out once the dictionary has loaded, since that decides which are words.
    private(set) var contactNames: [String: String] = [:]
    private var contactSpelling: [String: String] = [:]
    private func refreshContactNames() {
        guard let d = dict else { return }
        contactNames = contactSpelling.filter { Names.fromContacts($0.key, commonness: d.commonness($0.key)) }
    }

    /// One tap the keyboard learned from: where it landed relative to the key, in key widths and heights.
    func noteTap(_ c: Character, _ dx: Double, _ dy: Double) {
        guard let i = LetterPairs.index[c], i < 26 else { return }
        keyTaps[i] += 1
        var list = recent[String(c)] ?? []
        list.append(Pt(x: Float(dx), y: Float(dy)))
        if list.count > Self.recentPerKey { list.removeFirst(list.count - Self.recentPerKey) }
        recent[String(c)] = list
    }

    /// Autocorrect fixed a word: the letters you meant but missed.
    func noteMistyped(typed: String, meant: String) {
        let t = Array(typed.lowercased()), m = Array(meant.lowercased())
        guard t.count == m.count else { return }
        for (a, b) in zip(t, m) where a != b { if let i = LetterPairs.index[b], i < 26 { keyErrors[i] += 1 } }
    }

    /// You fixed a tap on this letter yourself, with backspace.
    func noteMissed(_ c: Character) {
        guard let i = LetterPairs.index[c], i < 26 else { return }
        keyErrors[i] += 1; count("handFixes")
    }

    /// Start a change-log entry: a word autocorrect changed, you picked from the bar, or you fixed with backspace.
    func logChange(prev: String?, typed: String, shown: String, how: String, fixes: String) -> Int {
        let id = (changes.last?.id ?? 0) + 1
        changes.append(Change(id: id, time: Date(), prev: prev, typed: typed, shown: shown, how: how, fixes: fixes))
        if changes.count > Self.logSize { changes.removeFirst(changes.count - Self.logSize) }
        changed()
        return id
    }

    /// Update a change-log entry (undone, taps learned).
    func updateChange(_ id: Int?, _ edit: (inout Change) -> Void) {
        guard let id, let i = changes.lastIndex(where: { $0.id == id }) else { return }
        edit(&changes[i])
    }

    func learned(_ n: Int) { guard n > 0 else { return }; count("learned", by: n); unsaved += n; if unsaved >= 40 { save() } }
    func changed() { unsaved += 1; if unsaved >= 40 { save() } }

    func save() {
        unsaved = 0
        let s = Saved(model: model.state, personal: personal, kept: kept, stats: stats, days: days, recent: recent,
                      keyTaps: keyTaps, keyErrors: keyErrors, width: width, savedAt: Date(), habits: habits, changes: changes)
        guard let data = Store.encode(s) else { return }
        // Shared folder first (works only with Full Access); keep the private copy current too, as a fallback.
        if let f = Store.groupFile, (try? data.write(to: f, options: .atomic)) != nil { sharing = true } else { sharing = false }
        if let f = localFile { try? data.write(to: f, options: .atomic) }
    }
}
