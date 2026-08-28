import AppKit
import RoundtripCore
import SwiftUI

@MainActor
struct RoundtripCommands: Commands {
    @ObservedObject var state: AppState
    @ObservedObject var navigation: MainNavigation

    var body: some Commands {
        CommandMenu("Roundtrip") {
            Button("Show Overview") {
                showOverview()
            }
            .keyboardShortcut("0", modifiers: [.command])

            Divider()

            Button("Today") {
                select(.today)
            }
            .keyboardShortcut("1", modifiers: [.command])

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

            Divider()

            Button("Show Network Detail") {
                showNetworkDetail()
            }
            .keyboardShortcut("n", modifiers: [.command, .option])
        }
    }

    private func select(_ period: UsagePeriod) {
        state.selectPeriod(period)
        showOverview()
    }

    private func showOverview() {
        RoundtripDiagnostics.ui.info("Opened overview from native command")
        navigation.show(.overview)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showNetworkDetail() {
        guard state.status.selectedNetwork != nil else {
            showOverview()
            return
        }

        RoundtripDiagnostics.ui.info("Opened network detail from native command")
        navigation.openDetail(from: .overview)
        NSApp.activate(ignoringOtherApps: true)
    }
}
