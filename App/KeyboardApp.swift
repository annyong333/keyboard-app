import SwiftUI

@main
struct KeyboardApp: App {
    var body: some Scene {
        WindowGroup { SetupView() }
    }
}

/// The app you open from the home screen: how to switch the keyboard on, and a box to try it in.
struct SetupView: View {
    @State private var sample = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("A keyboard that learns where you actually tap. Every word you finish teaches it a little more about where your fingers land, so it reads your taps better the more you use it.")
                }
                Section("Turn on Tap Keyboard") {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    Text("Tap Keyboards, then switch on Tap Keyboard. Leave “Allow Full Access” off: it isn't needed.")
                    Text("Then in any app, tap the globe key (bottom left) until Tap Keyboard appears.")
                }
                Section("Try it here") {
                    TextField("Type something…", text: $sample, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section("Tips") {
                    Text("Tapping space may fix a mistyped word. Tap backspace straight away, or the word in quotes above the keys, to undo it. Undo the same word twice and it's added to your dictionary.")
                }
                Section("Privacy") {
                    Text("Without Full Access, iOS gives the keyboard no internet connection. What it learns stays in the keyboard on this phone.")
                }
            }
            .navigationTitle("Tap Keyboard")
        }
    }
}
