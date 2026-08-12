import SwiftUI

@main
struct RoundtripApp: App {
    @StateObject private var state = AppState()

    init() {
        RoundtripDiagnostics.app.info("Roundtrip app launched")
    }

    var body: some Scene {
        MenuBarExtra("Roundtrip", systemImage: "arrow.left.arrow.right") {
            MenuBarView(state: state)
        }
        .menuBarExtraStyle(.window)

        WindowGroup("Roundtrip", id: "main") {
            ContentView(state: state)
        }
        .defaultSize(width: 760, height: 560)
        .commands {
            RoundtripCommands(state: state)
        }

        Window("Network Detail", id: "network-detail") {
            NetworkDetailView(state: state)
        }
        .defaultSize(width: 720, height: 560)

        Settings {
            SettingsView(state: state)
        }
    }
}
