import SwiftUI

@main
struct RoundtripApp: App {
    @StateObject private var state = AppState()
    @StateObject private var navigation = MainNavigation()
    @State private var settingsWindow = SettingsWindowController()
    @AppStorage(RoundtripTextSize.preferenceKey) private var textSize = RoundtripTextSize.standard
    @AppStorage(MenuBarMode.preferenceKey) private var menuBarMode = MenuBarMode.dailyTotal

    init() {
        RoundtripDiagnostics.app.info("Roundtrip app launched")
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(state: state, onSettings: showSettings)
                .environment(\.roundtripTextSize, textSize)
        } label: {
            MenuBarExtraLabel(state: state, mode: menuBarMode)
        }
        .menuBarExtraStyle(.window)

        Window("Roundtrip", id: "main") {
            ContentView(state: state, navigation: navigation, onSettings: showSettings)
                .environment(\.roundtripTextSize, textSize)
        }
        .windowToolbarStyle(.unified(showsTitle: true))
        .defaultSize(width: 820, height: 560)
        .commands {
            RoundtripCommands(state: state, navigation: navigation, onSettings: showSettings)
        }
    }

    private func showSettings() {
        settingsWindow.showSettings(for: state)
    }
}
