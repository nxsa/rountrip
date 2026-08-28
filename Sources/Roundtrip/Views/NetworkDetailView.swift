import AppKit
import RoundtripCore
import SwiftUI

struct NetworkDetailView: View {
    @ObservedObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var section: DashboardSection = .networks
    @State private var wifiInfo = WiFiConnectionInfo(bssid: nil, security: nil)
    @State private var limitEnabled = false
    @State private var limitValue = "0"
    @State private var limitUnit = "GB"

    private let calendar = Calendar.autoupdatingCurrent

    var body: some View {
        Group {
            if let connection = state.status.selectedNetwork {
                HStack(spacing: 0) {
                    DashboardSidebar(section: $section, onSettings: openSettingsWindow)
                    Rectangle()
                        .fill(RoundtripPalette.separator)
                        .frame(width: 1)
                    content(connection)
                }
                .background(RoundtripPalette.content)
            } else {
                VStack(spacing: 8) {
                    Text("No network selected")
                        .font(.headline)
                    Text("Choose a network from the overview to see its history.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
            }
        }
        .frame(minWidth: 820, minHeight: 560)
        .onAppear {
            state.refresh()
            reloadWiFiInfo()
            loadLimitPreferences()
        }
        .onChange(of: state.status.selectedNetwork) { _ in
            reloadWiFiInfo()
            loadLimitPreferences()
        }
    }

    private func content(_ connection: NetworkConnection) -> some View {
        VStack(spacing: 0) {
            toolbar(connection)
            Rectangle()
                .fill(RoundtripPalette.separator)
                .frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    metricsRow
                    usageChart
                    detailsGrid
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func toolbar(_ connection: NetworkConnection) -> some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(RoundtripPalette.textSecondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Back")
            .accessibilityLabel("Back")

            VStack(alignment: .leading, spacing: 2) {
                Text(connection.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(RoundtripPalette.textPrimary)
                    .lineLimit(1)
                Text(subtitleText(connection))
                    .font(.system(size: 12))
                    .foregroundStyle(RoundtripPalette.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            RangeSelector(selected: state.status.detailPeriod) { period in
                state.selectDetailPeriod(period)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 64)
    }

    private func subtitleText(_ connection: NetworkConnection) -> String {
        var parts: [String] = []
        if let firstSeen = state.status.detailFirstSeen {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d, yyyy"
            parts.append("First seen \(formatter.string(from: firstSeen))")
        }
        parts.append("\(state.status.detailSessionCount) sessions")
        return parts.joined(separator: " · ")
    }

    private var metricsRow: some View {
        HStack(spacing: 0) {
            DashboardMetric(
                title: "Total \(state.status.detailPeriod.shortTitle.lowercased())",
                icon: "gauge",
                value: state.status.detailSummary.totalBytes,
                iconColor: RoundtripPalette.textSecondary,
                emphasized: true
            )
            DashboardMetricDivider()
            DashboardMetric(
                title: "Download",
                icon: "arrow.down",
                value: state.status.detailSummary.downloadedBytes,
                iconColor: RoundtripPalette.accent
            )
            DashboardMetricDivider()
            DashboardMetric(
                title: "Upload",
                icon: "arrow.up",
                value: state.status.detailSummary.uploadedBytes,
                iconColor: RoundtripPalette.green
            )
            DashboardMetricDivider()
            DashboardMetric(
                title: busiestTitle,
                icon: "chart.bar",
                value: busiestBytes,
                iconColor: RoundtripPalette.textSecondary
            )
        }
    }

    private var busiestTitle: String {
        guard let point = busiestPoint else { return "Busiest" }
        return "Busiest · \(pointDateLabel(point.date))"
    }

    private var busiestBytes: UInt64 {
        busiestPoint?.summary.totalBytes ?? 0
    }

    private var busiestPoint: UsageChartPoint? {
        state.status.detailChartPoints.max { $0.summary.totalBytes < $1.summary.totalBytes }
    }

    private var usageChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(chartTitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(RoundtripPalette.textPrimary)
            chartBars
                .frame(height: 130)
            chartAxis
                .frame(height: 12)
        }
    }

    private var chartTitle: String {
        let granularity = UsageAggregator.chartGranularity(for: state.status.detailPeriod)
        return granularity == .hourly ? "Hourly usage" : "Daily usage"
    }

    private var chartBars: some View {
        GeometryReader { geometry in
            let points = state.status.detailChartPoints
            let maximum = max(points.map(\.summary.totalBytes).max() ?? 0, 1)
            let busiestID = points.max { $0.summary.totalBytes < $1.summary.totalBytes }?.id
            let gap: CGFloat = points.count > 10 ? 3 : 8
            let columnWidth = max(
                (geometry.size.width - gap * CGFloat(max(points.count - 1, 0))) / CGFloat(max(points.count, 1)),
                1
            )

            HStack(alignment: .bottom, spacing: gap) {
                ForEach(points) { point in
                    let downloadHeight = CGFloat(point.summary.downloadedBytes) / CGFloat(maximum) * 120
                    let uploadHeight = CGFloat(point.summary.uploadedBytes) / CGFloat(maximum) * 120

                    VStack(spacing: 1) {
                        if downloadHeight > 0 {
                            Rectangle()
                                .fill(point.id == busiestID ? RoundtripPalette.chartBar : RoundtripPalette.chartBarDim)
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
                }
            }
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
        let granularity = UsageAggregator.chartGranularity(for: state.status.detailPeriod)
        let points = state.status.detailChartPoints
        let dates = Self.downsample(points.isEmpty ? fallbackSlotDates : points.map(\.date))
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
        state.status.detailChartPoints.count > 7
    }

    private var fallbackSlotDates: [Date] {
        let granularity = UsageAggregator.chartGranularity(for: state.status.detailPeriod)
        let interval = UsageAggregator.range(
            for: state.status.detailPeriod,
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

    private func pointDateLabel(_ date: Date) -> String {
        let granularity = UsageAggregator.chartGranularity(for: state.status.detailPeriod)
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

    private var detailsGrid: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Details")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(RoundtripPalette.textPrimary)
                .padding(.bottom, 8)
            detailRow("BSSID", value: wifiInfo.bssid ?? "—")
            detailSeparator
            detailRow("Security", value: wifiInfo.security ?? "—")
            detailSeparator
            detailRow("Channel", value: "—")
            detailSeparator
            detailRow("Average session", value: averageSessionLabel)
            detailSeparator
            dataLimitRow
        }
    }

    private func detailRow(_ key: String, value: String) -> some View {
        HStack(spacing: 0) {
            Text(key)
                .font(.system(size: 12))
                .foregroundStyle(RoundtripPalette.textSecondary)
                .frame(width: 160, alignment: .leading)
            Text(value)
                .font(.system(size: 12))
                .foregroundStyle(RoundtripPalette.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .frame(height: 31)
    }

    private var detailSeparator: some View {
        Rectangle()
            .fill(RoundtripPalette.separator)
            .frame(height: 1)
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

    private var dataLimitRow: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Data limit")
                    .font(.system(size: 12))
                    .foregroundStyle(RoundtripPalette.textSecondary)
                Text("Alert when exceeded")
                    .font(.system(size: 11))
                    .foregroundStyle(RoundtripPalette.textSecondary)
            }
            .frame(width: 160, alignment: .leading)

            Spacer(minLength: 0)

            Toggle("", isOn: $limitEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .onChange(of: limitEnabled) { _ in saveLimitPreferences() }

            TextField("0", text: $limitValue)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 12))
                .frame(width: 64, height: 23)
                .padding(.horizontal, 6)
                .background(RoundtripPalette.selected)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .onChange(of: limitValue) { _ in saveLimitPreferences() }

            Picker("", selection: $limitUnit) {
                Text("MB").tag("MB")
                Text("GB").tag("GB")
                Text("TB").tag("TB")
            }
            .pickerStyle(.menu)
            .fixedSize()
            .frame(height: 23)
            .padding(.horizontal, 8)
            .background(RoundtripPalette.selected)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .onChange(of: limitUnit) { _ in saveLimitPreferences() }
        }
        .frame(height: 45)
    }

    private func reloadWiFiInfo() {
        guard let connection = state.status.selectedNetwork else { return }
        wifiInfo = WiFiConnectionInfoProvider.info(for: connection.interfaceName)
    }

    private var limitDefaultsKey: String {
        guard let identifier = state.status.selectedNetwork?.identifier else {
            return "networkDataLimit"
        }
        return "networkDataLimit.\(identifier)"
    }

    private func loadLimitPreferences() {
        let defaults = UserDefaults.standard
        let key = limitDefaultsKey
        limitEnabled = defaults.bool(forKey: key + ".enabled")
        limitValue = defaults.string(forKey: key + ".value") ?? "0"
        limitUnit = defaults.string(forKey: key + ".unit") ?? "GB"
    }

    private func saveLimitPreferences() {
        let defaults = UserDefaults.standard
        let key = limitDefaultsKey
        defaults.set(limitEnabled, forKey: key + ".enabled")
        defaults.set(limitValue, forKey: key + ".value")
        defaults.set(limitUnit, forKey: key + ".unit")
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
}
