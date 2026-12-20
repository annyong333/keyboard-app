import Charts
import LocalAuthentication
import SwiftUI

/// How you're doing: what the keyboard has learned about your taps, how your accuracy is changing, and what's left.
struct DashboardView: View {
    @ObservedObject var insights: Insights
    @Environment(\.scenePhase) private var phase
    /// The change log and learned words show real words you typed, so they stay hidden until Face ID (or the
    /// passcode) says it's you, and hide again whenever the app goes into the background.
    @State private var unlocked = false

    var body: some View {
        NavigationStack {
            List {
                if !insights.connected {
                    Section {
                        Label("Not connected yet", systemImage: "link.badge.plus").font(.headline)
                        Text("To see your progress here, Thumbprint needs Full Access: Settings → General → Keyboard → Keyboards → Thumbprint → Allow Full Access. Then type a few sentences with Thumbprint and come back.")
                        Text("iOS warns that Full Access lets a keyboard send what you type over the internet. Thumbprint has no internet code at all; Full Access only lets the keyboard share what it learns with this app.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    summary
                    if insights.days.count >= 1 { trend }
                    heatmap
                    if !insights.problemKeys.isEmpty { problems }
                    if !insights.adjusted.isEmpty { adjusted }
                    if !insights.changes.isEmpty || !insights.personal.isEmpty {
                        if unlocked {
                            if !insights.changes.isEmpty { changeLog }
                            if !insights.personal.isEmpty { personalWords }
                        } else { locked }
                    }
                }
            }
            .navigationTitle("Progress")
            .onChange(of: phase) { p in if p != .active { unlocked = false } }
            .refreshable { insights.reload() }
        }
    }

    private func percent(_ v: Double?) -> String { v.map { "\(Int(($0 * 100).rounded()))%" } ?? "–" }

    private var summary: some View {
        Section {
            HStack {
                stat(insights.learned.formatted(), "taps learned")
                stat(insights.words.formatted(), "words typed")
            }
            HStack {
                stat(percent(insights.cleanRate), "words right first time")
                stat(percent(insights.autocorrectKept), "of fixes kept")
            }
        } footer: {
            Text("“Right first time” means no autocorrect fix was needed. “Fixes kept” counts autocorrect changes you didn't undo.")
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title2.bold()).foregroundStyle(HeatmapView.brand)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var trend: some View {
        Section("Accuracy by day") {
            Chart(insights.days) { d in
                LineMark(x: .value("Day", d.date, unit: .day), y: .value("Right first time", d.clean * 100))
                    .foregroundStyle(HeatmapView.brand)
                PointMark(x: .value("Day", d.date, unit: .day), y: .value("Right first time", d.clean * 100))
                    .foregroundStyle(HeatmapView.brand)
            }
            .chartYScale(domain: 50...100)
            .chartYAxis {
                AxisMarks { v in
                    AxisGridLine()
                    AxisValueLabel { if let d = v.as(Double.self) { Text("\(Int(d))%") } }
                }
            }
            .frame(height: 180)
            Text("Share of words typed right first time, for days with at least 5 words. It should rise as Thumbprint learns your taps.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var heatmap: some View {
        Section("Where you tap") {
            HeatmapView(insights: insights, highlight: Set(insights.problemKeys.map(\.id)))
                .padding(.vertical, 6)
            Text("Small dots are your recent taps. The big dot is where Thumbprint has learned you aim for that key, which is how it reads your taps. Orange keys are the ones you miss most.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var problems: some View {
        Section("Keys you miss most") {
            ForEach(insights.problemKeys) { k in
                HStack {
                    Text(String(k.id).uppercased()).font(.title3.bold()).frame(width: 30)
                    VStack(alignment: .leading) {
                        Text("Missed \(k.errors) of \(k.taps) taps (\(percent(k.errorRate)))")
                        if let d = k.driftWords { Text("You tend to hit it \(d).").font(.footnote).foregroundStyle(.secondary) }
                    }
                }
            }
        }
    }

    private var adjusted: some View {
        Section {
            ForEach(insights.adjusted.prefix(8)) { k in
                HStack {
                    Text(String(k.id).uppercased()).font(.title3.bold()).frame(width: 30)
                    Text("You hit it \(k.driftWords ?? ""), so Thumbprint now reads taps there as \(String(k.id).uppercased()).")
                }
            }
        } header: { Text("What it has adjusted") }
    }

    private var locked: some View {
        Section {
            Button { unlock() } label: { Label("Show what it learned", systemImage: "faceid") }
        } header: { Text("What it learned from your typing") } footer: {
            Text("The words autocorrect changed, the fixes you made, and the words it added to your dictionary. Hidden until you check it's you.")
        }
    }

    private func unlock() {
        let ctx = LAContext()
        var err: NSError?
        // Face ID, falling back to the phone's passcode. A phone with no passcode at all has nothing to check.
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else { unlocked = true; return }
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Show what Thumbprint learned from your typing") { ok, _ in
            DispatchQueue.main.async { if ok { unlocked = true } }
        }
    }

    private var changeLog: some View {
        Section {
            ForEach(insights.changes.prefix(50)) { c in
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.title).font(.body.weight(.semibold))
                    Text(c.detail).font(.footnote).foregroundStyle(.secondary)
                }
            }
        } header: { Text("Recent changes") } footer: {
            Text("Words autocorrect changed, you picked from the suggestions, or fixed with backspace, and what Thumbprint learned from each. Kept only on this phone, and not in password, email or web-address boxes.")
        }
    }

    private var personalWords: some View {
        Section {
            Text(insights.personal.sorted().joined(separator: ", "))
        } header: { Text("Words it added to your dictionary") } footer: {
            Text("Words you kept by undoing a correction or tapping them in quotes. Autocorrect leaves them alone now; fix one by hand and it’s taken back out.")
        }
    }
}
