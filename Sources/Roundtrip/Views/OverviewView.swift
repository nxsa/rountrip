import AppKit
import RoundtripCore
import SwiftUI

struct OverviewView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow
    @State private var section: DashboardSection = .overview
    @State private var selectedChartPoint: UsageChartPoint?

    private let calendar = Calendar.autoupdatingCurrent

    var body: some View {
        HStack(spacing: 0) {
            DashboardSidebar(section: $section, onSettings: openSettingsWindow)
            Rectangle()
                .fill(RoundtripPalette.separator)
                .frame(width: 1)
            content
        }
        .frame(minWidth: 820, minHeight: 560)
        .background(RoundtripPalette.content)
        .onAppear {
            state.refresh()
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            toolbar
            Rectangle()
                .fill(RoundtripPalette.separator)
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
                    .foregroundStyle(RoundtripPalette.textPrimary)
                Text(state.status.statusText)
                    .font(.system(size: 12))
                    .foregroundStyle(RoundtripPalette.textSecondary)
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
        .background(RoundtripPalette.control)
        .clipShape(Capsule())
    }

    private func selectorSegment(_ label: String, period: UsagePeriod) -> some View {
        let isSelected = state.status.selectedPeriod == period
        return Button {
            selectedChartPoint = nil
            withAnimation(.easeOut(duration: 0.15)) {
                state.selectPeriod(period)
            }
        } label: {
            Text(label)
                .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? RoundtripPalette.textPrimary : RoundtripPalette.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 23)
                .background(isSelected ? RoundtripPalette.selected : Color.clear)
                .clipShape(Capsule())
                .shadow(color: isSelected ? Color.black.opacity(0.18) : .clear, radius: 1.5, y: 0.75)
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
                    .foregroundStyle(RoundtripPalette.textPrimary)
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
                iconColor: RoundtripPalette.textSecondary,
                emphasized: true
            )
            metricDivider
            metricCell(
                title: "Download",
                icon: "arrow.down",
                value: state.status.selectedSummary.downloadedBytes,
                iconColor: RoundtripPalette.accent
            )
            metricDivider
            metricCell(
                title: "Upload",
                icon: "arrow.up",
                value: state.status.selectedSummary.uploadedBytes,
                iconColor: RoundtripPalette.green
            )
            metricDivider
            metricCell(
                title: "Avg / hour",
                icon: "activity",
                value: averagePerHour,
                iconColor: RoundtripPalette.textSecondary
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
            .foregroundStyle(RoundtripPalette.textSecondary)
            Text(UsageByteFormatter.string(from: value))
                .font(.system(size: emphasized ? 21 : 15, weight: emphasized ? .semibold : .medium))
                .foregroundStyle(RoundtripPalette.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 50)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(RoundtripPalette.separator)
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
                Text("Usage \(state.status.selectedPeriod.shortTitle.lowercased())")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(RoundtripPalette.textPrimary)
                Spacer(minLength: 0)
                legendItem("Download", color: RoundtripPalette.chartBar)
                legendItem("Upload", color: RoundtripPalette.green)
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
                .foregroundStyle(RoundtripPalette.textSecondary)
        }
    }

    private var chartBars: some View {
        ZStack(alignment: .top) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    selectedChartPoint = nil
                }

            GeometryReader { geometry in
                let points = state.status.selectedChartPoints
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
                        let isSelected = selectedChartPoint?.id == point.id

                        VStack(spacing: 1) {
                            if downloadHeight > 0 {
                                Rectangle()
                                    .fill(RoundtripPalette.chartBar)
                                    .frame(height: max(downloadHeight, 2))
                                    .clipShape(UnevenRoundedRectangle(
                                        topLeadingRadius: 2,
                                        bottomLeadingRadius: 0,
                                        bottomTrailingRadius: 0,
                                        topTrailingRadius: 2
                                    ))
                            }
                            if uploadHeight > 0 {
                                Rectangle()
                                    .fill(RoundtripPalette.green)
                                    .frame(height: max(uploadHeight, 2))
                                    .clipShape(UnevenRoundedRectangle(
                                        topLeadingRadius: 0,
                                        bottomLeadingRadius: 2,
                                        bottomTrailingRadius: 2,
                                        topTrailingRadius: 0
                                    ))
                            }
                        }
                        .frame(width: columnWidth)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .overlay {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 2)
                                    .stroke(RoundtripPalette.textPrimary.opacity(0.8), lineWidth: 1)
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
                        .accessibilityLabel(chartDateLabel(for: point.date))
                        .accessibilityValue(
                            "Total \(UsageByteFormatter.string(from: point.summary.totalBytes)), "
                                + "down \(UsageByteFormatter.string(from: point.summary.downloadedBytes)), "
                                + "up \(UsageByteFormatter.string(from: point.summary.uploadedBytes))"
                        )
                        .accessibilityHint("Shows the total, download, and upload for this point")
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                selectedChartPoint = nil
            }

            if let point = selectedChartPoint {
                selectionCapsule(point)
                    .zIndex(1)
                    .allowsHitTesting(false)
            }
        }
    }

    private func selectionCapsule(_ point: UsageChartPoint) -> some View {
        HStack(spacing: 8) {
            Text(chartDateLabel(for: point.date))
                .fontWeight(.medium)
                .foregroundStyle(RoundtripPalette.textPrimary)
            Text("·")
                .foregroundStyle(RoundtripPalette.textSecondary)
            selectionValue("Total", value: point.summary.totalBytes, color: RoundtripPalette.textPrimary)
            selectionValue("Down", value: point.summary.downloadedBytes, color: RoundtripPalette.accent)
            selectionValue("Up", value: point.summary.uploadedBytes, color: RoundtripPalette.green)
        }
        .font(.system(size: 11))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.regularMaterial)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(RoundtripPalette.textPrimary.opacity(0.12), lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
    }

    private func selectionValue(_ label: String, value: UInt64, color: Color) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .foregroundStyle(RoundtripPalette.textSecondary)
            Text(UsageByteFormatter.string(from: value))
                .fontWeight(.semibold)
                .foregroundStyle(color)
                .monospacedDigit()
        }
    }

    private func chartDateLabel(for date: Date) -> String {
        let granularity = UsageAggregator.overviewChartGranularity(for: state.status.selectedPeriod)
        switch granularity {
        case .hourly:
            return Self.hourFormatter.string(from: date)
        case .daily:
            return chartIsDense
                ? Self.monthDayFormatter.string(from: date)
                : Self.dayFormatter.string(from: date)
        case .weekly:
            return Self.monthDayFormatter.string(from: date)
        }
    }

    private var chartAxis: some View {
        let labels = chartAxisLabels
        return HStack(spacing: 0) {
            ForEach(labels, id: \.self) { label in
                Text(label)
                    .font(.system(size: 10))
                    .foregroundStyle(RoundtripPalette.textTertiary)
                    .frame(
                        maxWidth: .infinity,
                        alignment: label == labels.first
                            ? .leading
                            : label == labels.last ? .trailing : .center
                    )
            }
        }
    }

    private var chartAxisLabels: [String] {
        let granularity = UsageAggregator.overviewChartGranularity(for: state.status.selectedPeriod)
        let dates = chartLabelDates

        switch granularity {
        case .hourly:
            return dates.enumerated().map { index, date in
                index == dates.count - 1 ? "Now" : Self.hourFormatter.string(from: date)
            }
        case .daily:
            return dates.map {
                chartIsDense ? Self.monthDayFormatter.string(from: $0) : Self.dayFormatter.string(from: $0)
            }
        case .weekly:
            return dates.map { Self.monthDayFormatter.string(from: $0) }
        }
    }

    private var chartIsDense: Bool {
        let dataPoints = state.status.selectedChartPoints
        return (dataPoints.isEmpty ? chartSlotDates.count : dataPoints.count) > 7
    }

    private var chartLabelDates: [Date] {
        let points = state.status.selectedChartPoints
        let dates = points.isEmpty ? chartSlotDates : points.map(\.date)
        return Self.downsample(dates)
    }

    private var chartSlotDates: [Date] {
        let granularity = UsageAggregator.overviewChartGranularity(for: state.status.selectedPeriod)
        let interval = UsageAggregator.range(
            for: state.status.selectedPeriod,
            now: Date(),
            calendar: calendar
        )
        let component: Calendar.Component
        switch granularity {
        case .hourly: component = .hour
        case .daily: component = .day
        case .weekly: component = .weekOfYear
        }

        var dates: [Date] = []
        var cursor = interval.start
        while cursor < interval.end {
            dates.append(cursor)
            guard let next = calendar.date(byAdding: component, value: 1, to: cursor), next > cursor else {
                break
            }
            cursor = next
        }
        return dates
    }

    private static func downsample(_ dates: [Date]) -> [Date] {
        guard dates.count > 7 else { return dates }
        return (0..<7).map { index in
            dates[min(dates.count - 1, Int((Double(index) * Double(dates.count - 1)) / 6.0))]
        }
    }

    private static let hourFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "h a"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter
    }()

    private static let monthDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter
    }()

    private var networkBreakdown: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("By network")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(RoundtripPalette.textPrimary)
            networkTable
        }
    }

    private var networkTable: some View {
        VStack(spacing: 0) {
            ForEach(Array(networkRows.enumerated()), id: \.element.id) { index, usage in
                if index > 0 {
                    Rectangle()
                        .fill(RoundtripPalette.separator)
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
                        .foregroundStyle(
                            isHighlighted
                                ? RoundtripPalette.green
                                : RoundtripPalette.textTertiary.opacity(0.7)
                        )
                    Text(usage.connection.displayName)
                        .font(.system(size: 13, weight: isHighlighted ? .semibold : .regular))
                        .foregroundStyle(RoundtripPalette.textPrimary)
                        .lineLimit(1)
                }
                .frame(width: 170, alignment: .leading)

                Spacer(minLength: 0)

                networkBar(usage: usage)
                    .frame(width: 280, height: 5)

                Text(UsageByteFormatter.string(from: usage.summary.totalBytes))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(RoundtripPalette.textSecondary)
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
                    .fill(RoundtripPalette.control)
                Capsule()
                    .fill(fraction >= 1 ? RoundtripPalette.chartBar : RoundtripPalette.chartBarDim)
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
