import Foundation

/// Everything the keyboard knows about you. It lives only in the keyboard's own storage on this phone: the keyboard
/// doesn't ask for "Full Access", so iOS gives it no network and nothing you type can leave the device.
final class Brain {
    static let shared = Brain()

    let model = TapModel()
    private(set) var dict: WordList?
    private(set) var personal: [String] = []
    private var kept: [String: Int] = [:]
    private var unsaved = 0
    private let defaults = UserDefaults.standard

    private struct Saved: Codable { var model: ModelState; var personal: [String]; var kept: [String: Int] }

    private var file: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("brain.json")
    }

    private init() {
        if let f = file, let data = try? Data(contentsOf: f), let s = try? JSONDecoder().decode(Saved.self, from: data) {
            model.state = s.model; personal = s.personal; kept = s.kept
        }
        let words = personal
        DispatchQueue.global(qos: .userInitiated).async {
            guard let url = Bundle(for: Brain.self).url(forResource: "dictionary", withExtension: "json"),
                  let data = try? Data(contentsOf: url), let d = try? WordList(json: data) else { return }
            for w in words { d.addPersonal(w) }
            DispatchQueue.main.async { self.dict = d }
        }
    }

    var autocorrect: Bool {
        get { defaults.object(forKey: "autocorrect") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "autocorrect") }
    }

    func count(_ name: String, by n: Int = 1) { defaults.set(defaults.integer(forKey: name) + n, forKey: name) }
    func stat(_ name: String) -> Int { defaults.integer(forKey: name) }

    /// You undid a correction to keep this word; at 2 it joins your dictionary.
    func keptWord(_ w: String) {
        guard w.count >= 2, w.allSatisfy({ $0 >= "a" && $0 <= "z" }), dict?.has(w) != true else { return }
        let n = (kept[w] ?? 0) + 1
        kept[w] = n
        if n >= 2 { kept[w] = nil; if !personal.contains(w) { personal.append(w) }; dict?.addPersonal(w) }
        changed()
    }

    func learned(_ n: Int) { guard n > 0 else { return }; count("learned", by: n); unsaved += n; if unsaved >= 40 { save() } }
    func changed() { unsaved += 1; if unsaved >= 40 { save() } }

    func save() {
        unsaved = 0
        guard let f = file, let data = try? JSONEncoder().encode(Saved(model: model.state, personal: personal, kept: kept)) else { return }
        try? data.write(to: f, options: .atomic)
    }
}
