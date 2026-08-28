import AppKit
import RoundtripCore
import SwiftUI

struct OverviewView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow
    @State private var section: DashboardSection = .overview

    private let calendar = Calendar.autoupdatingCurrent

    var body: some View {
        HStack(spacing: 0) {
            DashboardSidebar(section: $section, onSettings: openSettingsWindow)
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(width: 1)
            content
        }
        .frame(minWidth: 820, minHeight: 560)
        .background(Color(nsColor: .textBackgroundColor))
        .onAppear {
            state.refresh()
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            toolbar
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
            switch section {
            case .overview:
                overviewBody
            case .networks:
                networksBody
            }
        }
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(section == .overview ? "Overview" : "Networks")
                    .font(.system(size: 16, weight: .semibold))
                Text(state.status.statusText)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if section == .overview {
                rangeSelector
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 64)
    }

    private var rangeSelector: some View {
        HStack(spacing: 2) {
            selectorSegment("Today", period: .today)
            selectorSegment("Week", period: .thisWeek)
            selectorSegment("Month", period: .thisMonth)
        }
        .padding(2)
        .frame(width: 197)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    private func selectorSegment(_ label: String, period: UsagePeriod) -> some View {
        let isSelected = state.status.selectedPeriod == period
        return Button {
            state.selectPeriod(period)
        } label: {
            Text(label)
                .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                .frame(maxWidth: .infinity)
                .frame(height: 23)
                .background(isSelected ? Color(nsColor: .textBackgroundColor) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
    }

    private var overviewBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                metricsRow
                usageChart
                networkBreakdown
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var networksBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("By network")
                    .font(.system(size: 13, weight: .semibold))
                networkTable
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var metricsRow: some View {
        HStack(spacing: 0) {
            metricCell(
                title: "Total usage",
                icon: "gauge",
                value: state.status.selectedSummary.totalBytes,
                iconColor: .secondary,
                emphasized: true
            )
            metricDivider
            metricCell(
                title: "Download",
                icon: "arrow.down",
                value: state.status.selectedSummary.downloadedBytes,
                iconColor: .accentColor
            )
            metricDivider
            metricCell(
                title: "Upload",
                icon: "arrow.up",
                value: state.status.selectedSummary.uploadedBytes,
                iconColor: .green
            )
            metricDivider
            metricCell(
                title: "Avg / hour",
                icon: "activity",
                value: averagePerHour,
                iconColor: .secondary
            )
        }
    }

    private func metricCell(
        title: String,
        icon: String,
        value: UInt64,
        iconColor: Color,
        emphasized: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(iconColor)
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            Text(UsageByteFormatter.string(from: value))
                .font(.system(size: emphasized ? 21 : 15, weight: emphasized ? .semibold : .medium))
                .foregroundStyle(.primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 50)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor))
            .frame(width: 1, height: 36)
    }

    private var averagePerHour: UInt64 {
        let interval = UsageAggregator.range(
            for: state.status.selectedPeriod,
            now: Date(),
            calendar: calendar
        )
        let hours = max(1, Int(interval.duration / 3600))
        return state.status.selectedSummary.totalBytes / UInt64(hours)
    }

    private var usageChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Text("Usage today")
                    .font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 0)
                legendItem("Download", color: .accentColor)
                legendItem("Upload", color: .green)
            }
            .frame(height: 16)
            chartBars
                .frame(height: 140)
            chartAxis
                .frame(height: 12)
        }
    }

    private func legendItem(_ label: String, color: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    private var chartBars: some View {
        GeometryReader { geometry in
            let points = state.status.todayChartPoints
            let maximum = max(points.map(\.summary.totalBytes).max() ?? 0, 1)
            let gap: CGFloat = 3
            let columnWidth = max(
                (geometry.size.width - gap * CGFloat(max(points.count - 1, 0))) / CGFloat(max(points.count, 1)),
                1
            )

            HStack(alignment: .bottom, spacing: gap) {
                ForEach(points) { point in
                    let downloadHeight = CGFloat(point.summary.downloadedBytes) / CGFloat(maximum) * 132
                    let uploadHeight = CGFloat(point.summary.uploadedBytes) / CGFloat(maximum) * 132

                    VStack(spacing: 0) {
                        if uploadHeight > 0 {
                            Rectangle()
                                .fill(Color.green)
                                .frame(height: max(uploadHeight, 2))
                        }
                        if downloadHeight > 0 {
                            Rectangle()
                                .fill(Color.accentColor)
                                .frame(height: max(downloadHeight, 2))
                        }
                    }
                    .frame(width: columnWidth)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 2))
        }
    }

    private var chartAxis: some View {
        let labels = ["12 AM", "4 AM", "8 AM", "12 PM", "4 PM", "8 PM", "Now"]
        return HStack(spacing: 0) {
            ForEach(labels, id: \.self) { label in
                Text(label)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .frame(
                        maxWidth: .infinity,
                        alignment: label == labels.first
                            ? .leading
                            : label == labels.last ? .trailing : .center
                    )
            }
        }
    }

    private var networkBreakdown: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("By network")
                .font(.system(size: 13, weight: .semibold))
            networkTable
        }
    }

    private var networkTable: some View {
        VStack(spacing: 0) {
            ForEach(Array(networkRows.enumerated()), id: \.element.id) { index, usage in
                if index > 0 {
                    Rectangle()
                        .fill(Color(nsColor: .separatorColor))
                        .frame(height: 1)
                }
                networkRow(usage: usage, isHighlighted: index == 0 && !state.status.networks.isEmpty)
            }
        }
    }

    private var networkRows: [NetworkUsage] {
        if !state.status.networks.isEmpty {
            return state.status.networks.sorted { $0.summary.totalBytes > $1.summary.totalBytes }
        }
        if let connection = state.status.connection {
            return [
                NetworkUsage(
                    connection: connection,
                    summary: UsageSummary(
                        downloadedBytes: state.status.currentSession?.downloadedBytes ?? 0,
                        uploadedBytes: state.status.currentSession?.uploadedBytes ?? 0
                    )
                )
            ]
        }
        return []
    }

    private func networkRow(usage: NetworkUsage, isHighlighted: Bool) -> some View {
        Button {
            state.selectNetwork(usage.connection)
            openWindow(id: "network-detail")
            NSApp.activate(ignoringOtherApps: true)
        } label: {
            HStack(spacing: 16) {
                HStack(spacing: 8) {
                    Image(systemName: "wifi")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isHighlighted ? Color.green : Color.secondary.opacity(0.6))
                    Text(usage.connection.displayName)
                        .font(.system(size: 13, weight: isHighlighted ? .semibold : .regular))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                .frame(width: 170, alignment: .leading)

                Spacer(minLength: 0)

                networkBar(usage: usage)
                    .frame(width: 280, height: 5)

                Text(UsageByteFormatter.string(from: usage.summary.totalBytes))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .frame(width: 74, alignment: .trailing)
            }
            .frame(height: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func networkBar(usage: NetworkUsage) -> some View {
        GeometryReader { geometry in
            let maximum = max(networkRows.map(\.summary.totalBytes).max() ?? 1, 1)
            let fraction = CGFloat(usage.summary.totalBytes) / CGFloat(maximum)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color(nsColor: .controlBackgroundColor))
                Capsule()
                    .fill(fraction >= 1 ? Color.accentColor : Color.accentColor.opacity(0.35))
                    .frame(width: geometry.size.width * fraction)
            }
        }
    }

    private func openSettingsWindow() {
        let selectors = ["showSettingsWindow:", "showPreferencesWindow:"]
        for name in selectors {
            let selector = NSSelectorFromString(name)
            if NSApp.responds(to: selector) {
                NSApp.sendAction(selector, to: nil, from: nil)
                return
            }
        }
    }
}
