import Foundation

/// What the keyboard knows about you, saved as one file. The keyboard writes it into the App Group folder it shares
/// with the Thumbprint app (iOS only allows that with Full Access on), so the app can show your progress. Without
/// Full Access it falls back to the keyboard's own private folder and the app sees nothing.
struct Saved: Codable {
    var model: ModelState
    var personal: [String]
    var kept: [String: Int]
    // Added for the dashboard; optional so older files still load.
    var stats: [String: Int]? = nil            // words, corrections, undos, learned (all time)
    var days: [String: DayStats]? = nil        // the same counts per day, keyed "2026-12-11"
    var recent: [String: [Pt]]? = nil          // each letter's last taps, as offsets from the key centre in key widths/heights
    var keyTaps: [Int]? = nil                  // taps learned from, per letter a-z
    var keyErrors: [Int]? = nil                // times a letter was mistyped (found when autocorrect fixed a word)
    var width: Double? = nil                   // keyboard width in points, to draw the model at the right scale
    var savedAt: Date? = nil
    var habits: Habits? = nil                  // what autocorrect learned from the changes you undid or kept
    var changes: [Change]? = nil               // the change log, oldest first
}

struct DayStats: Codable { var words = 0, corrections = 0, undos = 0, learned = 0 }
struct Pt: Codable { var x: Float, y: Float }

enum Store {
    static let group = "group.com.billroth.tapkeyboard"
    static let fileName = "brain.json"

    static var groupFile: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent(fileName)
    }

    /// Settings the app changes and the keyboard reads (autocorrect on/off, "reset learning" requests).
    static var shared: UserDefaults? { UserDefaults(suiteName: group) }

    static func load(_ url: URL?) -> Saved? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return try? dec.decode(Saved.self, from: data)
    }

    static func encode(_ s: Saved) -> Data? {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        return try? enc.encode(s)
    }

    static func dayKey(_ d: Date = Date()) -> String {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
}
