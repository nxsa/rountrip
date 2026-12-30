import RoundtripCore
import SwiftUI

struct DashboardMetrics: View {
    let summary: UsageSummary
    let fourth: DashboardMetric
    let change: Double?
    let period: UsageSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            MetricLayout {
                DashboardMetric(title: "Total usage", icon: "gauge", value: summary.totalBytes, emphasized: true)
                DashboardMetric(title: "Download", icon: "arrow.down", value: summary.downloadedBytes,
                                iconColor: RoundtripPalette.chartBar)
                DashboardMetric(title: "Upload", icon: "arrow.up", value: summary.uploadedBytes,
                                iconColor: RoundtripPalette.green)
                fourth
            }
            if let change {
                let percent = abs(change) < 0.001 ? "Less than 0.1%" : abs(change).formatted(.percent.precision(.fractionLength(0...1)))
                let direction = change == 0 ? "Unchanged" : "\(percent) \(change > 0 ? "higher" : "lower")"
                let unit = period.unit.rawValue.lowercased()
                let reference = period.followsCurrent ? "the same elapsed time in the previous \(unit)" : "the previous \(unit)"
                Text("\(direction) compared with \(reference)")
                    .roundtripFont(.callout)
                    .foregroundStyle(.secondary)
                    .help(period.followsCurrent ? "Compares complete minutes since the start of each period." : "Compares complete calendar periods.")
            }
        }
    }
}

/// Measure the formatted values before deciding whether all four fit.
private struct MetricLayout: Layout {
    private let gap: CGFloat = 18

    private func columns(for subviews: Subviews, width: CGFloat) -> [CGFloat] {
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        let full = widths.reduce(0, +) + gap * 3
        if full <= width {
            return widths.map { $0 + (width - full) / 4 }
        }
        let left = max(widths[0], widths[2])
        let right = max(widths[1], widths[3])
        let slack = (width - left - right - gap) / 2
        return slack >= 0 ? [left + slack, right + slack] : [width]
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.reduce(CGFloat.zero) { $0 + $1.sizeThatFits(.unspecified).width } + gap * 3
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? ideal
        let rows = subviews.count / columns(for: subviews, width: width).count
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        return CGSize(width: width, height: CGFloat(rows) * (height + gap) - gap)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = columns(for: subviews, width: bounds.width)
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        for (index, view) in subviews.enumerated() {
            let column = index % widths.count
            let x = bounds.minX + widths.prefix(column).reduce(0, +) + CGFloat(column) * gap
            let y = bounds.minY + CGFloat(index / widths.count) * (height + gap)
            view.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: .unspecified)
        }
    }
}

struct DashboardMetric: View {
    let title: String
    let icon: String
    let value: UInt64?
    var iconColor = RoundtripPalette.textSecondary
    var emphasized = false
    var helpText: String?

    @Environment(\.roundtripTextSize) private var textSize
    @Environment(\.dateChange) private var change
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon).imageScale(.small).foregroundStyle(iconColor)
            }
            .roundtripFont(.callout)
            .foregroundStyle(.secondary)
            Text(value.map(UsagePlot.bytes) ?? "—")
                .font(.system(size: (emphasized ? 28 : 18) * textSize.scale, weight: emphasized ? .semibold : .medium))
                .monospacedDigit()
                .contentTransition(reduced ? .identity : .numericText())
                .animation(reduced ? nil : RoundtripMotion.period, value: change.revision)
                .frame(height: 34 * textSize.scale, alignment: .center)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
        .help(helpText ?? title)
    }
}

struct UsageEmptyState: View {
    let title: String
    let message: String
    var activity: Date?
    var onSelect: ((UsageSelection) -> Void)?

    var body: some View {
        VStack(spacing: 8) {
            Text(title).roundtripFont(.headline).accessibilityAddTraits(.isHeader)
            Text(message).roundtripFont(.callout).foregroundStyle(.secondary)
            if let activity, let onSelect {
                Button("Show \(activity.formatted(date: .abbreviated, time: .omitted))") {
                    onSelect(UsageSelection(.day, date: activity))
                }
                .padding(.top, 4)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: 160)
    }
}

extension UsageBarChart {
    static func dashboardHeight(in size: CGSize) -> CGFloat {
        min(300, max(140, 140 + (size.height - 500) * 0.32 + (size.width - 630) * 0.08))
    }
}
