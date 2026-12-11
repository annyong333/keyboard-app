import Charts
import SwiftUI

/// Type the phrase shown, with the Thumbprint keyboard. Autocorrect is off in this box, so the score is how well the
/// keyboard read your taps. Correct words teach the keyboard, as everywhere; watch your accuracy climb.
struct PracticeView: View {
    @ObservedObject var insights: Insights
    @State private var index = Int.random(in: 0..<Self.phrases.count)
    @State private var typed = ""
    @State private var last: Result?
    @State private var session: [Result] = []
    @State private var history: [Entry] = Self.loadHistory()
    @FocusState private var focused: Bool

    struct Result { let phrase: String; let typed: String; let right: Int; let total: Int }
    struct Entry: Codable, Identifiable { var id: Date { date }; let date: Date; let right: Int; let total: Int }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(Self.phrases[index]).font(.title3.weight(.semibold)).padding(.vertical, 4)
                    TextField("Type it here with Thumbprint", text: $typed, axis: .vertical)
                        .focused($focused)
                        // Autocorrect off here, so each word is scored on what your taps typed, not on autocorrect's fix.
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
                    Text("Use the Thumbprint keyboard (tap the globe key if another keyboard shows). Autocorrect is off here, so the score shows how well Thumbprint reads your taps. Type at your normal speed and don't fix mistakes.")
                }

                if let r = last {
                    Section("Last phrase") {
                        Text("\(r.right) of \(r.total) words right").font(.headline)
                            .foregroundStyle(r.right == r.total ? .green : .orange)
                        if r.right < r.total { Text("You typed: \(r.typed)").font(.footnote).foregroundStyle(.secondary) }
                    }
                }

                if !session.isEmpty {
                    Section("This session") {
                        let right = session.map(\.right).reduce(0, +), total = session.map(\.total).reduce(0, +)
                        Text("\(session.count) phrases · \(right) of \(total) words right (\(total > 0 ? right * 100 / total : 0)%)")
                    }
                }

                if daily.count >= 2 {
                    Section("Practice accuracy by day") {
                        Chart(daily) { d in
                            LineMark(x: .value("Day", d.id, unit: .day), y: .value("Words right", d.rate * 100)).foregroundStyle(HeatmapView.brand)
                            PointMark(x: .value("Day", d.id, unit: .day), y: .value("Words right", d.rate * 100)).foregroundStyle(HeatmapView.brand)
                        }
                        .chartYScale(domain: 50...100)
                        .frame(height: 160)
                    }
                }
            }
            .navigationTitle("Practice")
            .onAppear { focused = true }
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

    private static func words(_ s: String) -> [String] {
        s.lowercased().split(whereSeparator: { $0 == " " || $0 == "\n" })
            .map { $0.filter { $0.isLetter || $0 == "'" || $0 == "’" }.replacingOccurrences(of: "’", with: "'") }
            .filter { !$0.isEmpty }
    }

    private func check() {
        guard !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let want = Self.words(Self.phrases[index]), got = Self.words(typed)
        var right = 0
        for (i, w) in want.enumerated() where i < got.count && got[i] == w { right += 1 }
        let r = Result(phrase: Self.phrases[index], typed: typed, right: right, total: want.count)
        last = r; session.append(r)
        history.append(Entry(date: Date(), right: right, total: want.count))
        Self.saveHistory(history)
        next()
        insights.reload()
    }

    private func next() {
        typed = ""
        var n = index
        while n == index { n = Int.random(in: 0..<Self.phrases.count) }
        index = n
        focused = true
    }

    private static func loadHistory() -> [Entry] {
        guard let d = UserDefaults.standard.data(forKey: "practiceHistory") else { return [] }
        return (try? JSONDecoder().decode([Entry].self, from: d)) ?? []
    }
    private static func saveHistory(_ h: [Entry]) {
        if let d = try? JSONEncoder().encode(h.suffix(2000)) { UserDefaults.standard.set(d, forKey: "practiceHistory") }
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
