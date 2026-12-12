import Charts
import SwiftUI

/// Type the phrase shown, with the Thumbprint keyboard. Autocorrect is off in this box, so the score is how many letters
/// the keyboard read right from your taps, like the web lab. Correct words teach the keyboard, as everywhere.
struct PracticeView: View {
    @ObservedObject var insights: Insights
    @State private var index = Int.random(in: 0..<Self.phrases.count)
    @State private var typed = ""
    @State private var last: Result?
    @State private var session: [Result] = []
    @State private var history: [Entry] = Self.loadHistory()
    @FocusState private var focused: Bool

    struct Result { let phrase: String; let typed: String; let score: Score }
    struct Entry: Codable, Identifiable { var id: Date { date }; let date: Date; let right: Int; let total: Int }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(Self.phrases[index]).font(.title3.weight(.semibold)).padding(.vertical, 4)
                    TextField("Tap here and type it with Thumbprint", text: $typed, axis: .vertical)
                        .focused($focused)
                        // Autocorrect off here, so each letter is scored on what your taps typed, not on autocorrect's fix.
                        // Thumbprint obeys this, as it does in password and email boxes.
                        .autocorrectionDisabled(true)
                        .submitLabel(.done)
                        .onSubmit(check)
                        .onChange(of: typed) { v in if v.hasSuffix("\n") { typed.removeLast(); check() } }
                    HStack {
                        Button("Check", action: check).buttonStyle(.borderedProminent).tint(HeatmapView.brand).disabled(typed.isEmpty)
                        Spacer()
                        Button("Skip") { next() }
                    }
                } header: { Text("Type this") } footer: {
                    Text("Use the Thumbprint keyboard (tap the globe key if another keyboard shows). Autocorrect is off here, so the score shows how well Thumbprint reads your taps. Type at your normal speed and don't fix mistakes. Tap Done above the keyboard to put it away.")
                }

                if let r = last {
                    Section("Last phrase") {
                        let s = r.score
                        Text(s.mistakes == 0 ? "Every letter right" : "\(s.mistakes) letter\(s.mistakes == 1 ? "" : "s") wrong out of \(s.total) (\(s.percent)% right)")
                            .font(.headline).foregroundStyle(s.mistakes == 0 ? .green : .orange)
                        if s.mistakes > 0 {
                            Text(highlighted(r.typed, s.wrongTyped)).font(.body.monospaced())
                            if !s.missed.isEmpty {
                                Text("Meant to type: " + Self.tally(s.missed)).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !session.isEmpty {
                    Section("This session") {
                        let total = session.map(\.score.total).reduce(0, +), wrong = session.map(\.score.mistakes).reduce(0, +)
                        Text("\(session.count) phrase\(session.count == 1 ? "" : "s") · \(wrong) of \(total) letters wrong (\(total > 0 ? max(0, total - wrong) * 100 / total : 0)% right)")
                        let missed = session.flatMap(\.score.missed)
                        if !missed.isEmpty { Text("Letters you missed: " + Self.tally(missed)).font(.footnote).foregroundStyle(.secondary) }
                    }
                }

                if daily.count >= 2 {
                    Section("Letters right, by day") {
                        Chart(daily) { d in
                            LineMark(x: .value("Day", d.id, unit: .day), y: .value("Letters right", d.rate * 100)).foregroundStyle(HeatmapView.brand)
                            PointMark(x: .value("Day", d.id, unit: .day), y: .value("Letters right", d.rate * 100)).foregroundStyle(HeatmapView.brand)
                        }
                        .chartYScale(domain: 80...100)
                        .frame(height: 160)
                    }
                }
            }
            .navigationTitle("Practice")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = false }
                }
            }
        }
    }

    struct DayRate: Identifiable { let id: Date; let rate: Double }

    private var daily: [DayRate] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: history) { cal.startOfDay(for: $0.date) }
        return groups.map { day, es in
            DayRate(id: day, rate: Double(es.map(\.right).reduce(0, +)) / Double(max(1, es.map(\.total).reduce(0, +))))
        }.sorted { $0.id < $1.id }
    }

    /// How a phrase was typed, letter by letter: lined up with the phrase allowing for wrong, missing and extra letters.
    struct Score {
        let total: Int              // letters in the phrase
        let mistakes: Int           // wrong + missing + extra letters
        let wrongTyped: Set<Int>    // which of the typed letters were wrong or extra (counting letters only)
        let missed: [Character]     // the letters you meant but didn't get
        var percent: Int { total > 0 ? max(0, total - mistakes) * 100 / total : 0 }
    }

    private static func letters(_ s: String) -> [Character] {
        s.lowercased().replacingOccurrences(of: "’", with: "'").filter { $0.isLetter || $0 == "'" }.map { $0 }
    }

    static func score(_ phrase: String, _ typed: String) -> Score {
        let a = letters(phrase), b = letters(typed), n = a.count, m = b.count
        var d = [[Int]](repeating: [Int](repeating: 0, count: m + 1), count: n + 1)
        for i in 0...n { d[i][0] = i }
        for j in 0...m { d[0][j] = j }
        if n > 0 && m > 0 {
            for i in 1...n { for j in 1...m {
                d[i][j] = min(d[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1), d[i - 1][j] + 1, d[i][j - 1] + 1)
            } }
        }
        var i = n, j = m, wrong = Set<Int>(), missed: [Character] = []
        while i > 0 || j > 0 {
            if i > 0 && j > 0 && d[i][j] == d[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1) {
                if a[i - 1] != b[j - 1] { wrong.insert(j - 1); missed.append(a[i - 1]) }
                i -= 1; j -= 1
            } else if i > 0 && d[i][j] == d[i - 1][j] + 1 { missed.append(a[i - 1]); i -= 1 }
            else { wrong.insert(j - 1); j -= 1 }
        }
        return Score(total: n, mistakes: d[n][m], wrongTyped: wrong, missed: missed.reversed())
    }

    /// "e ×2, r" for a list of letters.
    static func tally(_ cs: [Character]) -> String {
        var counts: [Character: Int] = [:]
        for c in cs where c != "'" { counts[c, default: 0] += 1 }
        return counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map { $0.value > 1 ? "\($0.key) ×\($0.value)" : String($0.key) }.joined(separator: ", ")
    }

    /// What you typed, with the wrong letters in red.
    private func highlighted(_ typed: String, _ wrong: Set<Int>) -> AttributedString {
        var out = AttributedString()
        var k = 0
        for ch in typed {
            var piece = AttributedString(String(ch))
            let isLetter = ch.isLetter || ch == "'" || ch == "’"
            if isLetter {
                if wrong.contains(k) { piece.foregroundColor = .red; piece.font = .body.monospaced().bold() }
                k += 1
            }
            out += piece
        }
        return out
    }

    private func check() {
        guard !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let s = Self.score(Self.phrases[index], typed)
        let r = Result(phrase: Self.phrases[index], typed: typed, score: s)
        last = r; session.append(r)
        history.append(Entry(date: Date(), right: max(0, s.total - s.mistakes), total: s.total))
        Self.saveHistory(history)
        next()
        insights.reload()
    }

    private func next() {
        typed = ""
        var n = index
        while n == index { n = Int.random(in: 0..<Self.phrases.count) }
        index = n
    }

    private static func loadHistory() -> [Entry] {
        guard let d = UserDefaults.standard.data(forKey: "practiceLetters") else { return [] }
        return (try? JSONDecoder().decode([Entry].self, from: d)) ?? []
    }
    private static func saveHistory(_ h: [Entry]) {
        if let d = try? JSONEncoder().encode(h.suffix(2000)) { UserDefaults.standard.set(d, forKey: "practiceLetters") }
    }

    /// Everyday messages: common words, every letter, a few apostrophes.
    static let phrases = [
        "I'm running a little late but I'll be there soon",
        "Can you pick up some milk on the way home",
        "It's going to be cold this weekend so bring a jacket",
        "Let's grab dinner Friday if you're free",
        "I don't think that's going to work for me",
        "The quick brown fox jumps over the lazy dog",
        "What time does the game start tonight",
        "Thanks for the help yesterday it made a big difference",
        "Just checked and the package should arrive tomorrow",
        "Do you want to watch a movie later",
        "I can't find my keys have you seen them anywhere",
        "We should plan a trip somewhere warm this winter",
        "Happy birthday hope you have an amazing day",
        "Sounds good I'll call you when I get out of work",
        "Did you see the message from the school",
        "My phone is almost dead so text me instead",
        "That was the best pizza I've had in a long time",
        "Could you send me the address again please",
        "I'm not sure yet but I'll let you know by noon",
        "Traffic is terrible today so I'm taking the back roads",
        "Are we still meeting at the coffee shop",
        "Don't forget to bring the charger",
        "He said it's fine to bring a friend along",
        "Just landed and heading to the hotel now",
        "Please remember to lock the back door",
        "They're playing really well this season",
        "We need to buy groceries before the weekend",
        "I'll be working from home for the rest of the week",
        "Who's driving to the party on Saturday",
        "Zoe brought fresh juice and quick snacks for everyone",
        "You're right I should have asked first",
        "The meeting moved to three so we have extra time",
        "Can't wait to see you next month",
        "Let me know when you're on your way",
        "It's been a crazy week but things are calming down",
        "Jack quietly fixed the wobbly table by the window",
        "I just started reading a new book and it's great",
        "What do you want for dinner tonight",
        "We're almost there just a few more minutes",
        "Grab an extra box of pens from the supply room",
    ]
}
