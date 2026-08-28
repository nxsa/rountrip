import RoundtripCore
import SwiftUI

struct DashboardMetric: View {
    let title: String
    let icon: String
    let value: UInt64
    let iconColor: Color
    var emphasized = false

    var body: some View {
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
}

struct DashboardMetricDivider: View {
    var body: some View {
        Rectangle()
            .fill(RoundtripPalette.separator)
            .frame(width: 1, height: 36)
    }
}
