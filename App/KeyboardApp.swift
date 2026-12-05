import SwiftUI

@main
struct KeyboardApp: App {
    var body: some Scene {
        WindowGroup {
            SetupView()
        }
    }
}

struct SetupView: View {
    @State private var sample = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Turn on Tap Keyboard") {
                    Text("1. Open Settings → General → Keyboard → Keyboards")
                    Text("2. Tap \"Add New Keyboard…\" and choose Tap Keyboard")
                    Text("3. In any text field, hold the globe key and pick Tap Keyboard")
                }
                Section("Try it here") {
                    TextField("Type something", text: $sample)
                }
            }
            .navigationTitle("Tap Keyboard")
        }
    }
}
