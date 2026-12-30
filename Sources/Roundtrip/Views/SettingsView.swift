import RoundtripCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var state: AppState
    @AppStorage("samplingInterval") private var samplingInterval = 10.0
    @AppStorage(RoundtripTextSize.preferenceKey) private var textSize = RoundtripTextSize.standard
    @State private var launchAtLogin = LaunchAtLoginManager.isEnabled
    @State private var launchAtLoginError: String?
    @State private var showingClearHistory = false
    @State private var clearHistoryFailed = false
    @State private var historyCleared = false

    @State private var info: UsageStore.StorageInfo?
    @State private var visible = true
    @State private var showingExport = false
    @FocusState private var exportFocused: Bool
    @AccessibilityFocusState private var errorFocused: Bool

    var body: some View {
        Form {
            Section("General") {
                #if DEBUG
                Toggle("Launch Roundtrip at login", isOn: .constant(false))
                    .disabled(true)
                Text("Launch at login is disabled in debug builds.")
                    .roundtripFont(.caption)
                    .foregroundStyle(.secondary)
                #else
                Toggle("Launch Roundtrip at login", isOn: launchAtLoginBinding)
                if let launchAtLoginError {
                    Text(launchAtLoginError)
                        .accessibilityFocused($errorFocused)
                        .onAppear { errorFocused = true }
                        .roundtripFont(.caption)
                        .foregroundStyle(.red)
                }
                #endif

                Picker("Sampling interval", selection: $samplingInterval) {
                    Text("5 seconds").tag(5.0)
                    Text("10 seconds").tag(10.0)
                    Text("15 seconds").tag(15.0)
                }
                .onChange(of: samplingInterval) { state.updateSamplingInterval($0) }
                note("Shorter intervals update live rates more often and use more energy.")
            }

            Section("Appearance") {
                MenuBarModePicker()
                Picker("Text size", selection: $textSize) {
                    Text("Standard").tag(RoundtripTextSize.standard)
                    Text("Large").tag(RoundtripTextSize.large)
                }
                LabeledContent("Preview", value: "Today · 1.25 GB")
                    .roundtripFont(.body)
            }

            Section("Data") {
                if state.status.storage.needsAttention {
                    UsageStorageNotice(storage: state.status.storage, onRetry: state.refresh)
                    if state.status.storage == .liveOnly {
                        Text("Reopen Roundtrip to try saving usage again.")
                            .roundtripFont(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    LabeledContent("Storage") {
                        Text("Saved on this Mac")
                            .foregroundStyle(.secondary)
                    }
                }
                if let info {
                    LabeledContent("Earliest usage", value: info.earliestUsage?.formatted(date: .abbreviated, time: .omitted) ?? "No usage")
                    LabeledContent("Saved networks", value: info.networkCount.formatted())
                    if let size = info.fileSize, let url = state.databaseURL {
                        LabeledContent("Database size", value: Int64(size).formatted(.byteCount(style: .file)))
                        Button("Reveal in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([url])
                        }
                    }
                }
                note("macOS requires Location Services to show Wi-Fi names. Usage tracking works without access.")
                if state.status.locationPermissionDenied {
                    Button("Location Settings…", action: MenuBarView.openLocationSettings)
                }
                if state.status.storage != .liveOnly {
                    note("History stays on this Mac until you clear it. Totals may differ from your provider’s meter.")
                    Button("Export Usage…") { showingExport = true }
                        .disabled(info?.earliestUsage == nil)
                        .focused($exportFocused)
                    Button("Clear History…", role: .destructive) {
                        historyCleared = false
                        clearHistoryFailed = false
                        showingClearHistory = true
                    }
                    if clearHistoryFailed {
                        Label("History couldn’t be cleared. Try Clear History again or reopen Roundtrip.", systemImage: "exclamationmark.triangle")
                            .accessibilityFocused($errorFocused)
                            .onAppear { errorFocused = true }
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if historyCleared {
                    Label("Usage history cleared", systemImage: "checkmark.circle")
                        .roundtripFont(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .noticeTransition(clearHistoryFailed)
        .onAppear { info = state.storageInfo() }
        .onChange(of: state.status.storage) { _ in
            if visible { info = state.storageInfo() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { notification in
            guard (notification.object as? NSWindow)?.identifier == SettingsWindowController.identifier else { return }
            visible = true
            info = state.storageInfo()
            launchAtLogin = LaunchAtLoginManager.isEnabled
        }
        .noticeTransition(historyCleared)
        .noticeTransition(launchAtLoginError != nil)
        .noticeTransition(state.status.storage.needsAttention)
        .dismissUsageSuccess($historyCleared, total: state.status.today.totalBytes)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { notification in
            if let window = notification.object as? NSWindow, window.identifier == SettingsWindowController.identifier {
                visible = false
                historyCleared = false
            }
        }
        .roundtripFont(.body)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showingExport, onDismiss: { exportFocused = true }) {
            if let url = state.databaseURL {
                UsageExportSheet(databaseURL: url)
            }
        }
        .alert("Clear usage history?", isPresented: $showingClearHistory) {
            Button("Cancel", role: .cancel) {}
                .keyboardShortcut(.defaultAction)
            Button("Clear History", role: .destructive) {
                historyCleared = state.clearHistory()
                clearHistoryFailed = !historyCleared
                info = state.storageInfo()
            }
        } message: {
            Text("This permanently deletes all usage, sessions, saved networks and unsaved samples on this Mac. Tracking will start again with the next sample.")
        }
        .environment(\.roundtripTextSize, textSize)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .roundtripFont(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { newValue in
                do {
                    try LaunchAtLoginManager.setEnabled(newValue)
                    launchAtLogin = newValue
                    launchAtLoginError = nil
                } catch {
                    launchAtLoginError = error.localizedDescription
                }
            }
        )
    }
}

#if DEBUG
#Preview("Settings") {
    SettingsView(state: .makePreview())
        .frame(width: 480, height: 360)
}
#endif
