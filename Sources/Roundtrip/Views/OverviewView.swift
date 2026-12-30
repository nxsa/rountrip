import RoundtripCore
import SwiftUI

struct OverviewView: View {
    @ObservedObject var state: AppState
    @ObservedObject var navigation: MainNavigation
    let onViewAll: () -> Void
    @State private var selectedChartDate: Date?

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    UsageStorageNotice(storage: state.status.storage, onRetry: state.refresh)
                    if state.status.overviewUsageAvailable && (state.status.selectedSummary.totalBytes > 0 || state.status.selectedChange != nil) {
                        metrics
                        UsageBarChart(
                            points: state.status.selectedChartPoints,
                            granularity: state.status.selectedPeriod.unit.granularity,
                            selectedDate: $selectedChartDate,
                            plotHeight: UsageBarChart.dashboardHeight(in: geometry.size)
                        )
                        if !state.status.networks.isEmpty { networkBreakdown }
                    } else {
                        emptyState
                    }
                }
                .noticeTransition(state.status.storage.needsAttention)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .dashboardTitle("Overview", subtitle: state.status.lastSampleDate == nil ? "Checking connection…" : state.status.statusText)
        .usageToolbar(selected: state.status.selectedPeriod, status: state.status, onSelect: state.selectRange)
        .onChange(of: state.status.selectedPeriod) { _ in selectedChartDate = nil }
    }

    @ViewBuilder private var emptyState: some View {
        if state.status.storage == .liveOnly && state.status.selectedPeriod != .today {
            Button("Show Today") { state.selectPeriod(.today) }
        } else if case .stale = state.status.storage {
            // The storage notice already explains the failure and offers Retry.
            EmptyView()
        } else if let activity = state.status.latestActivity {
            UsageEmptyState(title: "No usage in this period", message: "Jump to the most recent day with recorded traffic.",
                            activity: activity, onSelect: state.selectRange)
        } else if state.status.lastSampleDate == nil {
            UsageEmptyState(title: "Waiting for a network sample", message: "Usage will appear when Roundtrip detects traffic.")
        } else {
            UsageEmptyState(title: "No usage recorded yet", message: state.status.connection == nil
                            ? "Connect to a network to start recording usage."
                            : "Usage will appear as this Mac sends or receives data.")
        }
    }

    private var metrics: some View {
        let average = state.status.selectedInterval.flatMap {
            UsageAggregator.averageBytesPerHour(
                state.status.selectedSummary.totalBytes, in: $0,
                now: state.status.storage.lastUpdated ?? state.status.lastSampleDate ?? Date()
            )
        }
        return DashboardMetrics(
            summary: state.status.selectedSummary,
            fourth: DashboardMetric(title: "Avg. per hour", icon: "waveform", value: average,
                                    helpText: "Average usage per elapsed hour in the selected period."),
            change: state.status.selectedChange,
            period: state.status.selectedPeriod
        )
    }

    private var networkBreakdown: some View {
        LazyVStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("By network").roundtripFont(.subheadline, weight: .semibold).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("View All Networks", action: onViewAll).buttonStyle(.link)
            }
            ForEach(state.status.networks) { usage in
                NetworkShareRow(usage: usage, total: state.status.selectedSummary.totalBytes,
                                current: usage.id == state.status.connection?.id) {
                    state.selectNetwork(usage.connection, period: state.status.selectedPeriod)
                    navigation.openDetail(animated: !RoundtripMotion.keyboardEvent)
                }
            }
        }
    }
}

private struct NetworkShareRow: View {
    let usage: NetworkUsage
    let total: UInt64
    let current: Bool
    let open: () -> Void
    @Environment(\.roundtripTextSize) private var textSize
    @Environment(\.dateChange) private var change
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var hovered = false
    @FocusState private var focused: Bool

    var body: some View {
        let share = UsageAggregator.share(usage.summary.totalBytes, of: total)
        let percent = share.map { value in
            if value > 0 && value < 0.001 { return "<0.1%" }
            if value < 1 && value > 0.999 { return ">99.9%" }
            return value.formatted(.percent.precision(.fractionLength(0...1)))
        } ?? "—"
        let connection = usage.connection
        let amount = UsagePlot.bytes(usage.summary.totalBytes)
        Button(action: open) {
            HStack(spacing: 10) {
                HStack(spacing: 7) {
                    Image(systemName: connection.icon.symbol)
                        .foregroundStyle(current ? RoundtripPalette.green : RoundtripPalette.textSecondary)
                        .frame(width: 16)
                    Text(connection.displayName).roundtripFont(.subheadline, weight: current ? .semibold : .regular)
                        .lineLimit(1)
                }
                .frame(width: 165, alignment: .leading)
                GeometryReader { proxy in
                    Capsule().fill(RoundtripPalette.control)
                        .overlay(alignment: .leading) {
                            Capsule().fill(RoundtripPalette.chartBarMuted)
                                .frame(width: proxy.size.width * (share ?? 0))
                                .animation(reduced ? nil : RoundtripMotion.period, value: change.revision)
                        }
                }
                .frame(height: 8)
                Text(percent).foregroundStyle(.secondary).frame(width: 56 * textSize.scale, alignment: .trailing)
                Text(amount).fontWeight(.medium).frame(width: 92 * textSize.scale, alignment: .trailing)
                Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.secondary)
                    .opacity(hovered || focused ? 1 : 0)
                    .animation(reduced ? nil : RoundtripMotion.hover, value: hovered)
            }
            .roundtripFont(.callout)
            .monospacedDigit()
            .padding(.horizontal, 6)
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(FeedbackButtonStyle())
        .focused($focused)
        .onHover { hovered = $0 }
        .help("\(connection.displayName) · \(connection.icon.label) · Open Details")
        .accessibilityLabel(connection.displayName)
        .accessibilityValue("\(amount), \(percent) of total usage")
        .accessibilityHint("Open network details")
    }
}
