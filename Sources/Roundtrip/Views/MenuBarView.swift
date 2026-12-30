import AppKit
import RoundtripCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var state: AppState
    let onSettings: () -> Void
    @Environment(\.roundtripTextSize) private var textSize
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var showingResetConfirmation = false
    @State private var resetFailed = false
    @State private var resetSucceeded = false
    @State private var selectedChartDate: Date?
    @State private var hoveredAction: PopoverAction?
    @State private var visibleTip: PopoverAction?

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                content
            }
            .noticeTransition(showingResetConfirmation)
            .noticeTransition(resetFailed)
            if !showingResetConfirmation {
                footer
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
            }
        }
        .frame(width: 320)
        .background {
            Color(nsColor: .windowBackgroundColor)
                .opacity(reduceTransparency || contrast == .increased ? 1 : 0.82)
                .ignoresSafeArea()
        }
        // Draw above the glass group so its capsule can't clip the label.
        .overlayPreferenceValue(ActionBounds.self) { bounds in
            GeometryReader { proxy in
                if let tip = visibleTip, let anchor = bounds[tip] {
                    let rect = proxy[anchor]
                    Text(tip.rawValue)
                        .font(.callout)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
                        .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
                        .fixedSize()
                        .frame(width: rect.maxX, height: proxy.size.height,
                               alignment: tip == .reset ? .topTrailing : .bottomTrailing)
                        .offset(y: tip == .reset ? rect.maxY + 5 : rect.minY - proxy.size.height - 5)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .task(id: hoveredAction) {
            guard let action = hoveredAction else { return }
            do {
                try await Task.sleep(for: .milliseconds(400))
                try Task.checkCancellation()
                if hoveredAction == action { visibleTip = action }
            } catch {}
        }
        .dismissUsageSuccess($resetSucceeded, total: state.status.today.totalBytes)
        .onAppear {
            state.refresh()
        }
        .onDisappear {
            hoveredAction = nil
            visibleTip = nil
            showingResetConfirmation = false
            resetFailed = false
            selectedChartDate = nil
        }
    }

    @ViewBuilder
    private var content: some View {
        if showingResetConfirmation {
            resetConfirmation
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 194, alignment: .topLeading)
                .transition(.opacity)
        } else {
            normalContent.transition(.opacity)
        }
    }

    private var normalContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if state.status.todayUsageAvailable {
                metrics
                    .transaction { $0.animation = nil }
                    .contentShape(Rectangle())
                    .onTapGesture { selectedChartDate = nil }
                if resetSucceeded {
                    Label("Today’s usage cleared", systemImage: "checkmark.circle")
                        .roundtripFont(.caption)
                        .foregroundStyle(.secondary)
                } else if state.status.today.totalBytes == 0 {
                    Text("No usage recorded today.")
                        .roundtripFont(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    UsageBarChart(
                        points: state.status.todayChartPoints,
                        granularity: .hourly,
                        selectedDate: $selectedChartDate,
                        plotHeight: 74,
                        compact: true
                    )
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Today’s hourly usage across all networks")
                }
            }
            if state.status.storage.needsAttention {
                UsageStorageNotice(storage: state.status.storage, onRetry: state.refresh)
            }
            Divider()
            connectionRow
                .contentShape(Rectangle())
                .onTapGesture { selectedChartDate = nil }
            if let note = state.status.networkNameWarning {
                wifiNotice(note)
            }
        }
        .padding(16)
        .noticeTransition(state.status.storage.needsAttention)
        .noticeTransition(state.status.networkNameWarning != nil)
        .noticeTransition(resetSucceeded)
    }

    private func wifiNotice(_ note: String) -> some View {
        HStack(spacing: 8) {
            Text(note)
                .foregroundStyle(RoundtripPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if state.status.locationPermissionDenied {
                Button("Location Settings…", action: Self.openLocationSettings)
                    .controlSize(.small)
            }
        }
        .roundtripFont(.caption)
    }

    private func openNetworkSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.network") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    static func openLocationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private var connectionRow: some View {
        let connection = state.status.connection
        let icon = connection?.icon
        let isWaiting = state.status.lastSampleDate == nil
        let title = connection?.displayName ?? (isWaiting ? "Checking connection…" : "Offline")
        return HStack(spacing: 8) {
            Image(systemName: icon?.symbol ?? (isWaiting ? "network" : "wifi.slash"))
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(connection == nil ? Color.secondary : RoundtripPalette.green)
                .frame(width: 20)
                .help(icon?.label ?? title)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .roundtripFont(.subheadline, weight: .semibold)
                    .help(title)
                    .lineLimit(1)
                if connection != nil {
                    Text(connectionSubtitle)
                        .roundtripFont(.callout)
                        .foregroundStyle(.secondary)
                } else if !isWaiting {
                    Button("Network Settings…", action: openNetworkSettings)
                        .buttonStyle(.link)
                        .foregroundStyle(.tint)
                        .roundtripFont(.caption)
                }
            }

            Spacer(minLength: 0)
        }
    }

    private var resetButton: some View {
        Button {
            selectedChartDate = nil
            resetSucceeded = false
            resetFailed = false
            showingResetConfirmation = true
        } label: {
            Label("Reset Today", systemImage: "arrow.counterclockwise")
                .labelStyle(.iconOnly)
                .frame(width: 22, height: 22)
                .contentShape(Circle())
        }
        .modifier(PopoverIconStyle())
        .actionTip(.reset, hovered: $hoveredAction, visible: $visibleTip)
        .accessibilityLabel("Reset today’s usage across all networks")
    }

    private var connectionSubtitle: String {
        guard let session = state.status.currentSession else {
            return "Connected"
        }
        return "Connected · \(durationString(since: session.startedAt))"
    }

    private var metrics: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today · All networks")
                        .roundtripFont(.callout, weight: .medium)
                        .foregroundStyle(.secondary)
                    Text(UsagePlot.bytes(state.status.today.totalBytes))
                        .font(.system(size: 29 * textSize.scale, weight: .semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                if state.status.today.totalBytes > 0 { resetButton }
            }
            HStack(spacing: 10) {
                transfer("Download", symbol: "arrow.down", bytes: state.status.today.downloadedBytes, color: RoundtripPalette.chartBar)
                transfer("Upload", symbol: "arrow.up", bytes: state.status.today.uploadedBytes, color: RoundtripPalette.green)
            }
        }
    }

    private func transfer(_ title: String, symbol: String, bytes: UInt64, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol).foregroundStyle(color)
            }
            .roundtripFont(.caption, weight: .medium)
            .foregroundStyle(.secondary)
            Text(UsagePlot.bytes(bytes))
                .roundtripFont(.title3, weight: .medium)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .help(title)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button("Open Roundtrip") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            .buttonStyle(.link)
            .roundtripFont(.callout, weight: .medium)
            Spacer(minLength: 0)
            if #available(macOS 26, *) {
                secondaryActions.glassEffect(.regular, in: .capsule)
            } else {
                secondaryActions
            }
        }
    }

    private var secondaryActions: some View {
        HStack(spacing: 0) {
            Button(action: onSettings) {
                Label("Settings", systemImage: "gearshape")
                    .labelStyle(.iconOnly)
                    .frame(width: 36, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FeedbackButtonStyle(radius: 17))
            .actionTip(.settings, hovered: $hoveredAction, visible: $visibleTip)
            Menu {
                MenuBarModePicker().pickerStyle(.menu)
                Divider()
                Button("Quit Roundtrip") { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command)
            } label: {
                Label("More actions", systemImage: "ellipsis")
                    .labelStyle(.iconOnly)
                    .frame(width: 36, height: 34)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .actionTip(.more, hovered: $hoveredAction, visible: $visibleTip)
            .accessibilityLabel("More actions")
        }
        .padding(.horizontal, 3)
    }

    private var resetConfirmation: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Reset today’s tracking?")
                .roundtripFont(.headline)
            Text("This clears usage since local midnight across all networks. Earlier periods are preserved.")
                .roundtripFont(.caption)
                .foregroundStyle(.secondary)
            if resetFailed {
                Text("Today’s usage couldn’t be cleared. Try again.")
                    .roundtripFont(.caption)
                    .foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) {
                    showingResetConfirmation = false
                }
                .keyboardShortcut(.cancelAction)
                Button("Reset Today", role: .destructive) {
                    resetSucceeded = state.resetToday()
                    resetFailed = !resetSucceeded
                    if resetSucceeded { showingResetConfirmation = false }
                }
            }
            .roundtripFont(.caption)
        }
    }

    private func durationString(since start: Date) -> String {
        let elapsed = max(0, Int(Date().timeIntervalSince(start)))
        if elapsed < 60 { return "<1m" }
        let hours = elapsed / 3_600
        let minutes = (elapsed % 3_600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}

private enum PopoverAction: String {
    case reset = "Reset Today"
    case settings = "Settings"
    case more = "More actions"
}

private struct ActionBounds: PreferenceKey {
    static var defaultValue: [PopoverAction: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [PopoverAction: Anchor<CGRect>], nextValue: () -> [PopoverAction: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, next in next })
    }
}

private extension View {
    func actionTip(_ action: PopoverAction, hovered: Binding<PopoverAction?>, visible: Binding<PopoverAction?>) -> some View {
        anchorPreference(key: ActionBounds.self, value: .bounds) { [action: $0] }
            .onHover { inside in
                if inside {
                    visible.wrappedValue = nil
                    hovered.wrappedValue = action
                } else if hovered.wrappedValue == action {
                    hovered.wrappedValue = nil
                    visible.wrappedValue = nil
                }
            }
    }
}

private struct PopoverIconStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.buttonStyle(.glass).buttonBorderShape(.circle)
        } else {
            content.buttonStyle(FeedbackButtonStyle())
        }
    }
}

#if DEBUG
#Preview("Menu Bar Popover") {
    MenuBarView(state: .makePreview(), onSettings: {})
}
#endif
