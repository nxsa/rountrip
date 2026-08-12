import AppKit
import RoundtripCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow
    @State private var showingResetConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Divider()
            if showingResetConfirmation {
                resetConfirmation
            } else {
                todaySummary
                hourlyChart
                Divider()
                footer
            }
        }
        .padding(16)
        .frame(width: 320)
        .onAppear {
            state.refresh()
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(state.status.connection?.displayName ?? "No network")
                    .font(.headline)
                Text(connectionSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let warning = state.status.networkNameWarning {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            Button {
                showingResetConfirmation = true
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.caption.weight(.semibold))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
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

    private var todaySummary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Today")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(UsageByteFormatter.string(from: state.status.today.totalBytes))
                .font(.title2.weight(.semibold))
            HStack {
                Label(
                    UsageByteFormatter.string(from: state.status.today.downloadedBytes),
                    systemImage: "arrow.down"
                )
                Spacer()
                Label(
                    UsageByteFormatter.string(from: state.status.today.uploadedBytes),
                    systemImage: "arrow.up"
                )
            }
            .font(.caption)
            .foregroundStyle(.secondary)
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

    private var hourlyChart: some View {
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { geometry in
                let points = state.status.todayChartPoints
                let maximum = max(points.map(\.summary.totalBytes).max() ?? 0, 1)
                let spacing = CGFloat(max(points.count - 1, 1)) * 2
                let barWidth = max((geometry.size.width - spacing) / CGFloat(max(points.count, 1)), 1)

                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(points) { point in
                        let totalHeight = CGFloat(point.summary.totalBytes) / CGFloat(maximum) * geometry.size.height
                        let uploadHeight = point.summary.totalBytes == 0
                            ? 0
                            : totalHeight * CGFloat(point.summary.uploadedBytes) / CGFloat(point.summary.totalBytes)
                        let downloadHeight = totalHeight - uploadHeight

                        VStack(spacing: 0) {
                            Rectangle()
                                .fill(Color.green.opacity(0.85))
                                .frame(width: barWidth, height: uploadHeight)
                            Rectangle()
                                .fill(Color.accentColor.opacity(0.9))
                                .frame(width: barWidth, height: downloadHeight)
                        }
                        .frame(width: barWidth, height: geometry.size.height, alignment: .bottom)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(point.date.formatted(date: .omitted, time: .shortened))
                        .accessibilityValue(UsageByteFormatter.string(from: point.summary.totalBytes))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .frame(height: 56)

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
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Today’s hourly usage")
    }

    private var footer: some View {
        HStack {
            Button("Open Roundtrip…") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            .buttonStyle(.link)

            Spacer()

            Button("Quit ⌘Q") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.link)
        }
        .font(.caption)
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
