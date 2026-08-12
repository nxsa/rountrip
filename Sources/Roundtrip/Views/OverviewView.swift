import AppKit
import RoundtripCore
import SwiftUI

struct OverviewView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                usageSummary
                liveSession
                networkBreakdown
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(32)
        }
        .frame(minWidth: 640, minHeight: 420)
        .onAppear {
            state.refresh()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Overview")
                .font(.largeTitle.weight(.semibold))
            Text(state.status.statusText)
                .foregroundStyle(.secondary)
            if let warning = state.status.networkNameWarning {
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var usageSummary: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text(state.status.selectedPeriod.title)
                    .font(.headline)
                Spacer()
                Picker("Period", selection: Binding(
                    get: { state.status.selectedPeriod },
                    set: { state.selectPeriod($0) }
                )) {
                    ForEach(UsagePeriod.allCases, id: \.self) { period in
                        Text(period.title)
                            .tag(period)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 170)
            }
            Text(UsageByteFormatter.string(from: state.status.selectedSummary.totalBytes))
                .font(.system(size: 42, weight: .semibold, design: .rounded))
            HStack(spacing: 24) {
                usageMetric("Download", value: state.status.selectedSummary.downloadedBytes, symbol: "arrow.down")
                usageMetric("Upload", value: state.status.selectedSummary.uploadedBytes, symbol: "arrow.up")
            }
            .foregroundStyle(.secondary)
        }
    }

    private var liveSession: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Current session")
                .font(.headline)
            if let session = state.status.currentSession {
                LabeledContent("Network", value: session.connection.displayName)
                LabeledContent("Interface", value: session.connection.interfaceName)
                LabeledContent("Started", value: session.startedAt.formatted(date: .omitted, time: .shortened))
            } else {
                Text("Connect to a network to start tracking.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var networkBreakdown: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Networks")
                .font(.headline)
            if !state.status.networks.isEmpty {
                ForEach(state.status.networks) { usage in
                    networkRow(connection: usage.connection, summary: usage.summary)
                }
            } else if let connection = state.status.connection, !state.status.didResetToday {
                networkRow(
                    connection: connection,
                    summary: UsageSummary(
                        downloadedBytes: state.status.currentSession?.downloadedBytes ?? 0,
                        uploadedBytes: state.status.currentSession?.uploadedBytes ?? 0
                    )
                )
            } else {
                Text("No networks tracked yet")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func networkRow(connection: NetworkConnection, summary: UsageSummary) -> some View {
        Button {
            state.selectNetwork(connection)
            openWindow(id: "network-detail")
            NSApp.activate(ignoringOtherApps: true)
        } label: {
            HStack {
                Label(connection.displayName, systemImage: "wifi")
                Spacer()
                Text(UsageByteFormatter.string(from: summary.totalBytes))
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func usageMetric(_ title: String, value: UInt64, symbol: String) -> some View {
        Label {
            Text("\(title)  \(UsageByteFormatter.string(from: value))")
        } icon: {
            Image(systemName: symbol)
        }
    }
}
