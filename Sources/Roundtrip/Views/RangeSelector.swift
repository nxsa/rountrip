import RoundtripCore
import SwiftUI

struct RangeSelector: View {
    let selected: UsagePeriod
    let onSelect: (UsagePeriod) -> Void

    var body: some View {
        HStack(spacing: 2) {
            segment("Today", period: .today)
            segment("Week", period: .thisWeek)
            segment("Month", period: .thisMonth)
        }
        .padding(2)
        .frame(width: 197)
        .background(RoundtripPalette.control)
        .clipShape(Capsule())
    }

    private func segment(_ label: String, period: UsagePeriod) -> some View {
        let isSelected = selected == period
        return Button {
            onSelect(period)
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
}
