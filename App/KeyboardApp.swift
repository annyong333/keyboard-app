import AVFoundation
import Speech
import SwiftUI

@main
struct KeyboardApp: App {
    @StateObject private var insights = Insights()
    @Environment(\.scenePhase) private var phase
    @State private var tab = 0

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                DashboardView(insights: insights).tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }.tag(0)
                PracticeView(insights: insights).tabItem { Label("Practice", systemImage: "keyboard") }.tag(1)
                SetupView(insights: insights).tabItem { Label("Settings", systemImage: "gearshape") }.tag(2)
            }
            .onOpenURL { url in if url.host == "settings" { tab = 2 } }   // the keyboard's thumbprint button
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
                    ForEach(Theme.all) { t in
                        Button { insights.theme = t.id } label: { ThemeRow(theme: t, selected: insights.theme == t.id) }
                            .buttonStyle(.plain)
                    }
                } header: { Text("Keyboard theme") } footer: {
                    Text("Shows the next time the keyboard opens. Tap the thumbprint at the top left of the keyboard to come back here.")
                }
                Section {
                    Toggle("Autocorrect", isOn: Binding(get: { insights.autocorrect }, set: { insights.autocorrect = $0 }))
                } footer: {
                    Text("Tapping space may fix a mistyped word. Tap backspace straight away, or the word in quotes above the keys, to undo it. Undo it and the word is added to your dictionary, so it's left alone from then on (names in your contacts are too).")
                }
                VoiceSection()
                Section {
                    Button("Forget what it has learned", role: .destructive) { confirmReset = true }
                } footer: {
                    Text("Starts learning your taps from scratch. Happens the next time the keyboard opens.")
                }
                Section("Privacy") {
                    Text("Thumbprint has no internet code. iOS's Full Access warning is about what a keyboard could do; Thumbprint uses it only to share what it learns with this app, and for voice typing. Everything stays on this phone, including your voice, which isn't saved.")
                }
            }
            .navigationTitle("Thumbprint")
            .confirmationDialog("Forget everything Thumbprint has learned about your taps?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Forget it", role: .destructive) { insights.requestReset() }
            }
        }
    }
}

/// Turning on voice typing. The app has to ask for the microphone, since iOS doesn't let a keyboard ask.
struct VoiceSection: View {
    @Environment(\.scenePhase) private var phase
    @State private var mic = AVAudioSession.sharedInstance().recordPermission
    @State private var speech = SFSpeechRecognizer.authorizationStatus()
    @State private var status = Store.shared?.string(forKey: "voiceStatus")

    var body: some View {
        Section {
            if mic == .granted && speech == .authorized {
                Label("Voice typing is on", systemImage: "checkmark.circle.fill")
                if let status { LabeledContent("Last try", value: status) }
            } else if mic == .denied || speech == .denied || speech == .restricted {
                Text("The microphone or speech recognition is switched off for Thumbprint.")
                Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
            } else {
                Button("Turn on voice typing") { ask() }
            }
        } header: { Text("Voice typing") } footer: {
            Text("Tap the mic above the keys, talk, then tap anywhere to finish. Needs Full Access. Your voice is turned into text on this iPhone.")
        }
        .onChange(of: phase) { p in if p == .active { reload() } }
    }

    private func reload() {
        mic = AVAudioSession.sharedInstance().recordPermission
        speech = SFSpeechRecognizer.authorizationStatus()
        status = Store.shared?.string(forKey: "voiceStatus")
    }

    private func ask() {
        AVAudioSession.sharedInstance().requestRecordPermission { _ in
            SFSpeechRecognizer.requestAuthorization { _ in DispatchQueue.main.async { reload() } }
        }
    }
}

/// One theme in the picker: a small sample of the keyboard in its light and dark colours.
struct ThemeRow: View {
    let theme: Theme, selected: Bool

    var body: some View {
        HStack(spacing: 12) {
            sample(theme.light)
            sample(theme.dark)
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.name).font(.body.weight(.semibold))
                Text(theme.blurb).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(HeatmapView.brand).font(.title3) }
        }
        .contentShape(Rectangle())
    }

    private func color(_ v: RGBA) -> Color { Color(uiColor: UIColor(rgba: v)) }

    private func sample(_ p: Palette) -> some View {
        let bg: AnyShapeStyle = p.bg.count >= 2
            ? AnyShapeStyle(LinearGradient(colors: p.bg.map(color), startPoint: .topLeading, endPoint: .bottomTrailing))
            : AnyShapeStyle(color(p.bg.first ?? 0xFFFFFFFF))
        return VStack(spacing: 3) {
            HStack(spacing: 3) { ForEach(0..<4, id: \.self) { _ in RoundedRectangle(cornerRadius: 2).fill(color(p.key)).frame(width: 8, height: 10) } }
            HStack(spacing: 3) {
                RoundedRectangle(cornerRadius: 2).fill(color(p.fn)).frame(width: 8, height: 10)
                RoundedRectangle(cornerRadius: 2).fill(color(p.key)).frame(width: 13, height: 10)
                RoundedRectangle(cornerRadius: 2).fill(color(p.ret)).frame(width: 13, height: 10)
            }
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 6).fill(bg))
    }
}
