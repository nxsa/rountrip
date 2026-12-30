import AppKit
import RoundtripCore
import SwiftUI

@MainActor
struct RoundtripCommands: Commands {
    @ObservedObject var state: AppState
    @ObservedObject var navigation: MainNavigation
    @Environment(\.openWindow) private var openWindow
    let onSettings: () -> Void

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…", action: onSettings)
                .keyboardShortcut(",", modifiers: .command)
        }

        CommandMenu("Roundtrip") {
            Button("Back") {
                navigation.back()
                showMainWindow()
            }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(navigation.route != .detail)

            Button("Show Overview") {
                showOverview()
            }
            .keyboardShortcut("0", modifiers: [.command])

            Divider()

            Button("Today") {
                select(.today)
            }
            .keyboardShortcut("1", modifiers: [.command])

            Group {
                Button("Yesterday") {
                    select(.yesterday)
                }
                .keyboardShortcut("2", modifiers: [.command])

                Button("This Week") {
                    select(.thisWeek)
                }
                .keyboardShortcut("3", modifiers: [.command])

                Button("Last Week") {
                    select(.lastWeek)
                }
                .keyboardShortcut("4", modifiers: [.command])

                Button("This Month") {
                    select(.thisMonth)
                }
                .keyboardShortcut("5", modifiers: [.command])

                Button("Last Month") {
                    select(.lastMonth)
                }
                .keyboardShortcut("6", modifiers: [.command])
            }
            .disabled(state.status.storage == .liveOnly)

            Divider()

            Button("Show Network Detail") {
                showNetworkDetail()
            }
            .keyboardShortcut("n", modifiers: [.command, .option])
            .disabled(state.status.selectedNetwork == nil)
        }
    }

    private func select(_ period: UsagePeriod) {
        if navigation.route == .detail, state.status.selectedNetwork != nil {
            state.selectDetailPeriod(period)
            showMainWindow()
            return
        }
        if navigation.route == .networks {
            state.selectNetworkRange(UsageSelection(preset: period))
            showMainWindow()
            return
        }
        state.selectPeriod(period)
        showOverview()
    }

    private func showMainWindow() {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showOverview() {
        RoundtripDiagnostics.ui.info("Opened overview from native command")
        navigation.show(.overview)
        showMainWindow()
    }

    private func showNetworkDetail() {
        guard state.status.selectedNetwork != nil else {
            showOverview()
            return
        }

        RoundtripDiagnostics.ui.info("Opened network detail from native command")
        navigation.openDetail()
        showMainWindow()
    }
}
