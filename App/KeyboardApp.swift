import SwiftUI

@main
struct KeyboardApp: App {
    @StateObject private var insights = Insights()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            TabView {
                DashboardView(insights: insights).tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }
                PracticeView(insights: insights).tabItem { Label("Practice", systemImage: "keyboard") }
                SetupView(insights: insights).tabItem { Label("Settings", systemImage: "gearshape") }
            }
            .tint(HeatmapView.brand)
            .onAppear { insights.reload() }
            .onChange(of: phase) { p in if p == .active { insights.reload() } }
        }
    }
}

/// How to switch the keyboard on, and its settings.
struct SetupView: View {
    @ObservedObject var insights: Insights
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("A keyboard that learns where you actually tap. Every word you finish teaches it a little more about where your fingers land, so it reads your taps better the more you use it.")
                }
                Section("Turn on Thumbprint") {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    Text("Tap Keyboards, switch on Thumbprint, then switch on “Allow Full Access” so this app can show what it has learned.")
                    Text("Then in any app, tap the globe key (bottom left) until the purple Thumbprint keyboard appears.")
                }
                Section {
                    Toggle("Autocorrect", isOn: Binding(get: { insights.autocorrect }, set: { insights.autocorrect = $0 }))
                } footer: {
                    Text("Tapping space may fix a mistyped word. Tap backspace straight away, or the word in quotes above the keys, to undo it. Undo the same word twice and it's added to your dictionary.")
                }
                Section {
                    Button("Forget what it has learned", role: .destructive) { confirmReset = true }
                } footer: {
                    Text("Starts learning your taps from scratch. Happens the next time the keyboard opens.")
                }
                Section("Privacy") {
                    Text("Thumbprint has no internet code. iOS's Full Access warning is about what a keyboard could do; Thumbprint uses it only to share what it learns with this app. Everything stays on this phone.")
                }
            }
            .navigationTitle("Thumbprint")
            .confirmationDialog("Forget everything Thumbprint has learned about your taps?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Forget it", role: .destructive) { insights.requestReset() }
            }
        }
    }
}
