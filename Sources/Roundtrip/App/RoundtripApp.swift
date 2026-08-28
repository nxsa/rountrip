import SwiftUI

@main
struct RoundtripApp: App {
    @StateObject private var state = AppState()
    @StateObject private var navigation = MainNavigation()

    init() {
        RoundtripDiagnostics.app.info("Roundtrip app launched")
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(state: state)
        } label: {
            MenuBarExtraLabel(state: state)
        }
        .menuBarExtraStyle(.window)

        WindowGroup("Roundtrip", id: "main") {
            ContentView(state: state, navigation: navigation)
        }
        .defaultSize(width: 820, height: 560)
        .commands {
            RoundtripCommands(state: state, navigation: navigation)
        }

        Settings {
            SettingsView()
        }
    }
}
