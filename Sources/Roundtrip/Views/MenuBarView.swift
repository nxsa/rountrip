import AppKit
import RoundtripCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow
    @State private var showingResetConfirmation = false
    @State private var selectedChartPoint: UsageChartPoint?

    private let calendar = Calendar.autoupdatingCurrent

    var body: some View {
        content
        .contentShape(Rectangle())
        .onTapGesture {
            selectedChartPoint = nil
        }
        .onAppear {
            state.refresh()
        }
        .onDisappear {
            showingResetConfirmation = false
            selectedChartPoint = nil
        }
    }

    @ViewBuilder
    private var content: some View {
        switch state.status.popoverState {
        case .empty:
            MenuBarPopoverStateView(kind: .empty, onAction: nil)
        case .disconnected:
            MenuBarPopoverStateView(kind: .disconnected, onAction: openWiFiSettings)
        case .error:
            if state.status.locationPermissionDenied {
                MenuBarPopoverStateView(
                    kind: .error,
                    onAction: openLocationSettings,
                    messageOverride: "Roundtrip needs Location Services permission to identify Wi-Fi networks.",
                    actionTitleOverride: "Open Location Settings…"
                )
            } else {
                MenuBarPopoverStateView(
                    kind: .error,
                    onAction: state.refresh,
                    messageOverride: "Roundtrip couldn’t access its local usage data.",
                    actionTitleOverride: "Retry"
                )
            }
        case .normal:
            normalContent
        }
    }

    private var normalContent: some View {
        VStack(spacing: 0) {
            if showingResetConfirmation {
                resetConfirmation
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(16)
            } else {
                header
                    .frame(height: 48)
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedChartPoint = nil
                    }
                Divider()
                metrics
                    .frame(height: 48)
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedChartPoint = nil
                    }
                Divider()
                chart
                    .frame(height: 96)
                    .padding(.horizontal, 12)
                Divider()
                footer
                    .frame(height: 48)
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedChartPoint = nil
                    }
            }
        }
        .frame(width: 320, height: 242)
    }

    private func openWiFiSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.network") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func openLocationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.green)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 1) {
                Text(state.status.connection?.displayName ?? "No network")
                    .font(.system(size: 17, weight: .semibold))
                    .lineLimit(1)
                Text(connectionSubtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Button {
                showingResetConfirmation = true
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .help("Reset today’s tracking")
            .accessibilityLabel("Reset today’s tracking")
        }
    }

    private var connectionSubtitle: String {
        guard let session = state.status.currentSession else {
            return state.status.statusText
        }
        return "Connected · \(durationString(since: session.startedAt))"
    }

    private var metrics: some View {
        HStack(spacing: 0) {
            metric(
                title: "Total",
                value: state.status.today.totalBytes,
                symbol: "gauge",
                color: .secondary,
                emphasis: true
            )
            metric(
                title: "Down",
                value: state.status.today.downloadedBytes,
                symbol: "arrow.down",
                color: .accentColor,
                emphasis: false
            )
            metric(
                title: "Up",
                value: state.status.today.uploadedBytes,
                symbol: "arrow.up",
                color: .green,
                emphasis: false
            )
        }
    }

    private func metric(
        title: String,
        value: UInt64,
        symbol: String,
        color: Color,
        emphasis: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
            }
            .font(.system(size: 13))
            .foregroundStyle(color)
            Text(UsageByteFormatter.string(from: value))
                .font(.system(size: emphasis ? 21 : 18, weight: emphasis ? .semibold : .regular))
                .foregroundStyle(emphasis ? .primary : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .top) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedChartPoint = nil
                    }

                GeometryReader { geometry in
                    let points = state.status.todayChartPoints
                    let maximum = max(points.map(\.summary.totalBytes).max() ?? 0, 1)
                    let gap: CGFloat = 2
                    let barWidth = max(
                        (geometry.size.width - gap * CGFloat(max(points.count - 1, 0))) / CGFloat(max(points.count, 1)),
                        1
                    )
                    let currentHour = calendar.dateInterval(of: .hour, for: Date())?.start

                    HStack(alignment: .bottom, spacing: gap) {
                        ForEach(points) { point in
                            let height = CGFloat(point.summary.totalBytes) / CGFloat(maximum) * 68
                            let isCurrent = currentHour.map { point.date >= $0 } ?? false
                            let isSelected = selectedChartPoint?.id == point.id

                            Rectangle()
                                .fill(isCurrent ? Color.accentColor : Color.accentColor.opacity(0.2))
                                .frame(width: barWidth, height: max(height, point.summary.totalBytes == 0 ? 0 : 2))
                                .clipShape(RoundedRectangle(cornerRadius: 2))
                                .overlay {
                                    if isSelected {
                                        RoundedRectangle(cornerRadius: 2)
                                            .stroke(Color.primary.opacity(0.7), lineWidth: 1)
                                    }
                                }
                            .contentShape(Rectangle())
                            .highPriorityGesture(
                                TapGesture().onEnded {
                                    guard point.summary.totalBytes > 0 else {
                                        selectedChartPoint = nil
                                        return
                                    }
                                    selectedChartPoint = point
                                }
                            )
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(point.date.formatted(date: .omitted, time: .shortened))
                            .accessibilityValue(UsageByteFormatter.string(from: point.summary.totalBytes))
                            .accessibilityHint("Shows the total usage for this hour")
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    selectedChartPoint = nil
                }
                .frame(height: 70)

                if let selectedChartPoint {
                    HStack(spacing: 6) {
                        Text(selectedChartPoint.date.formatted(date: .omitted, time: .shortened))
                        Text("·")
                            .foregroundStyle(.secondary)
                        Text(UsageByteFormatter.string(from: selectedChartPoint.summary.totalBytes))
                            .fontWeight(.semibold)
                    }
                    .font(.system(size: 11))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.regularMaterial)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.primary.opacity(0.12), lineWidth: 1))
                    .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                    .zIndex(1)
                    .allowsHitTesting(false)
                }
            }

            HStack {
                Text("12 AM")
                Spacer()
                Text("6 AM")
                Spacer()
                Text("12 PM")
                Spacer()
                Text("6 PM")
                Spacer()
                Text("Now")
            }
            .font(.system(size: 11))
            .foregroundStyle(.tertiary)
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Today’s hourly usage")
    }

    private var footer: some View {
        HStack(alignment: .center) {
            Button("Open Roundtrip…") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
            .font(.system(size: 13))

            Spacer()

            Button("Quit ⌘Q") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .font(.system(size: 13))
        }
    }

    private var resetConfirmation: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Reset today’s tracking?")
                .font(.headline)
            Text("Only usage since local midnight will be removed. Previous periods remain stored.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Button("Reset Today", role: .destructive) {
                    state.resetToday()
                    showingResetConfirmation = false
                }
                Button("Cancel") {
                    showingResetConfirmation = false
                }
            }
            .font(.caption)
        }
    }

    private func durationString(since start: Date) -> String {
        let elapsed = max(0, Int(Date().timeIntervalSince(start)))
        let hours = elapsed / 3_600
        let minutes = (elapsed % 3_600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}
