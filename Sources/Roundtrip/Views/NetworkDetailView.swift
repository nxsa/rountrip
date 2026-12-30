import RoundtripCore
import SwiftUI

struct NetworkDetailView: View {
    @ObservedObject var state: AppState
    @State private var wifiInfo: WiFiConnectionInfo?
    @State private var selectedChartDate: Date?

    var body: some View {
        Group {
            if let connection = state.status.selectedNetwork {
                content
                    .dashboardTitle(connection.displayName, subtitle: subtitleText)
                    .modifier(DetailPeriodToolbar(state: state))
            } else {
                VStack(spacing: 8) {
                    Text("No network selected")
                        .roundtripFont(.headline)
                    Text("Choose a network from the overview to see its history.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            state.refresh()
            reloadWiFiInfo()
        }
        .onChange(of: state.status.selectedNetwork) { _ in
            selectedChartDate = nil
            reloadWiFiInfo()
        }
        .onChange(of: state.status.connection) { _ in
            reloadWiFiInfo()
        }
        .onChange(of: state.status.lastSampleDate) { _ in
            reloadWiFiInfo()
        }
        .onChange(of: state.status.detailFilter) { _ in
            selectedChartDate = nil
        }
    }

    private var content: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    UsageStorageNotice(storage: state.status.storage, onRetry: state.refresh)
                    if state.status.detailUsageAvailable {
                        if state.status.detailSummary.totalBytes > 0 || state.status.detailChange != nil {
                            metricsRow
                            if state.status.detailAllTime && busiestPoint == nil {
                                UsageEmptyState(title: "No usage recorded today",
                                                message: "The totals above include all recorded dates.",
                                                activity: state.status.detailLatestActivity, onSelect: state.selectDetailRange)
                            } else {
                                usageChart(height: UsageBarChart.dashboardHeight(in: geometry.size))
                            }
                        } else if let date = state.status.detailLatestActivity {
                            UsageEmptyState(title: "No usage in this period",
                                            message: "Jump to this network’s most recent day with recorded traffic.",
                                            activity: date, onSelect: state.selectDetailRange)
                        } else {
                            UsageEmptyState(title: "No usage recorded for this network",
                                            message: "Session history is available below.")
                        }
                        Divider()
                        detailsGrid
                    }
                }
                .noticeTransition(state.status.storage.needsAttention)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var subtitleText: String {
        let count = state.status.detailSessionCount
        let sessions = count == 1 ? "1 session" : "\(count) sessions"
        return sessions + (state.status.detailAllTime ? " all time" : " in period")
    }

    private var metricsRow: some View {
        DashboardMetrics(
            summary: state.status.detailSummary,
            fourth: DashboardMetric(title: state.status.detailAllTime ? "Busiest today" : busiestTitle,
                                    icon: "chart.bar", value: busiestPoint?.summary.totalBytes),
            change: state.status.detailChange,
            period: state.status.detailPeriod
        )
    }

    private var busiestTitle: String {
        guard let point = busiestPoint else { return "Busiest" }
        let date = granularity == .hourly
            ? point.date.formatted(date: .omitted, time: .shortened)
            : point.date.formatted(.dateTime.month(.abbreviated).day())
        return "Busiest · \(date)"
    }

    private var busiestPoint: UsageChartPoint? {
        guard let point = state.status.detailChartPoints.max(by: { $0.summary.totalBytes < $1.summary.totalBytes }),
              point.summary.totalBytes > 0 else { return nil }
        return point
    }

    private func usageChart(height: CGFloat) -> some View {
        UsageBarChart(
            points: state.status.detailChartPoints,
            granularity: granularity,
            selectedDate: $selectedChartDate,
            plotHeight: height,
            title: state.status.detailChartDay.map { "Hourly usage · " + $0.formatted(date: .abbreviated, time: .omitted) }
                ?? (state.status.detailAllTime ? "Hourly usage today" : nil)
        )
    }

    private var granularity: UsageChartGranularity {
        state.status.detailGranularity
    }

    private var detailsGrid: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Lifetime history")
                .roundtripFont(.subheadline, weight: .semibold)
                .foregroundStyle(RoundtripPalette.textPrimary)
                .padding(.bottom, 8)
                .accessibilityAddTraits(.isHeader)
            if let first = state.status.detailFirstSeen {
                detailRow("First seen", value: first.formatted(date: .abbreviated, time: .shortened))
            }
            detailRow("Sessions", value: state.status.detailLifetimeSessions.formatted())
            detailRow("Average session", value: averageSessionLabel)
            if let wifiInfo, wifiInfo.networkID == state.status.selectedLiveWiFi?.id {
                Text("Current Wi-Fi")
                    .roundtripFont(.subheadline, weight: .semibold)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 16)
                if let bssid = wifiInfo.bssid {
                    detailRow("Current BSSID", value: bssid)
                }
                if let security = wifiInfo.security {
                    detailRow("Current Wi-Fi security", value: security)
                }
            }
        }
    }

    private func detailRow(_ key: String, value: String) -> some View {
        HStack(spacing: 12) {
            Text(key)
                .roundtripFont(.callout)
                .foregroundStyle(RoundtripPalette.textSecondary)
                .frame(width: 160, alignment: .leading)
            Text(value)
                .roundtripFont(.callout)
                .foregroundStyle(RoundtripPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .frame(minHeight: 31)
        .accessibilityElement(children: .combine)
    }

    private var averageSessionLabel: String {
        guard let duration = state.status.detailAverageSession else { return "—" }
        let total = Int(duration)
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }

    private func reloadWiFiInfo() {
        wifiInfo = state.status.selectedLiveWiFi.flatMap(WiFiConnectionInfoProvider.info(for:))
    }
}

private struct DetailPeriodToolbar: ViewModifier {
    @ObservedObject var state: AppState

    func body(content: Content) -> some View {
        if state.status.detailFilter.calendarPeriod == nil {
            content.toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu(state.status.detailFilter.title(at: state.status.periodReferenceDate)) {
                        ForEach(UsagePeriod.allCases, id: \.self) { period in
                            Button(period.title) { state.selectDetailPeriod(period) }
                        }
                    }
                    .help("Choose a usage period")
                }
            }
        } else {
            content.usageToolbar(
                selected: state.status.detailPeriod,
                status: state.status,
                onSelect: state.selectDetailRange,
                onAllTime: {
                    if let connection = state.status.selectedNetwork {
                        state.selectNetwork(connection, period: nil)
                    }
                }
            )
        }
    }
}
