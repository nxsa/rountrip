import AppKit
import RoundtripCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow
    @State private var showingResetConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(state.status.connection?.displayName ?? "No network")
                    .font(.headline)
            Text(state.status.statusText)
                .font(.caption)
                .foregroundStyle(.secondary)

            if let warning = state.status.networkNameWarning {
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Today")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(UsageByteFormatter.string(from: state.status.today.totalBytes))
                    .font(.title2.weight(.semibold))
                HStack {
                    Label(UsageByteFormatter.string(from: state.status.today.downloadedBytes), systemImage: "arrow.down")
                    Spacer()
                    Label(UsageByteFormatter.string(from: state.status.today.uploadedBytes), systemImage: "arrow.up")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if state.status.didResetBaseline {
                Text("Counter reset; baseline re-established")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Button("View Details") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }

            Button("Reset Today…", role: .destructive) {
                showingResetConfirmation = true
            }

            if #available(macOS 14.0, *) {
                SettingsLink {
                    Text("Settings…")
                }
            } else {
                Button("Settings…") {
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                }
            }

            Button("Quit Roundtrip") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(16)
        .frame(width: 300)
        .onAppear {
            state.refresh()
        }
        .confirmationDialog(
            "Reset today’s tracking?",
            isPresented: $showingResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Reset Today", role: .destructive) {
                state.resetToday()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes only usage recorded since local midnight. Previous days remain stored on this Mac.")
        }
    }
}
