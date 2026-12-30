import RoundtripCore
import SwiftUI

struct RangeSelector: View {
    let selected: UsageSelection
    let now: Date
    let onSelect: (UsageSelection) -> Void
    var onAllTime: (() -> Void)? = nil
    var networkFilter: NetworkDateFilter?
    var applyFilter: ((NetworkDateFilter) -> Void)?

    @Environment(\.calendar) private var calendar
    @State private var showingCalendar = false

    private var interval: DateInterval {
        networkFilter?.interval(at: now, calendar: calendar) ?? selected.interval(at: now, calendar: calendar)
    }

    private var dateLabel: String {
        if let networkFilter, networkFilter.calendarPeriod == nil {
            return networkFilter.title(at: now, calendar: calendar)
        }
        if selected.followsCurrent {
            switch selected.unit {
            case .day: return "Today"
            case .week: return "This Week"
            case .month: return "This Month"
            }
        }
        switch selected.unit {
        case .day:
            return interval.start.formatted(date: .abbreviated, time: .omitted)
        case .week:
            let lastDay = interval.end.addingTimeInterval(-1)
            if !calendar.isDate(interval.start, equalTo: lastDay, toGranularity: .year) {
                let style = Date.FormatStyle().day().month(.twoDigits).year(.twoDigits)
                return interval.start.formatted(style) + "–" + lastDay.formatted(style)
            }
            let range = interval.start..<lastDay
            return range.formatted(.interval.day().month(.abbreviated).year())
        case .month:
            return interval.start.formatted(.dateTime.month(.wide).year())
        }
    }

    var body: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: 4) { controls }
        } else {
            controls
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            unitPicker.rangePill(width: 104)
            dateNavigation.rangePill(width: 220)
        }
        .controlSize(.regular)
        .roundtripFont(.body)
        .buttonStyle(.borderless)
        .fixedSize()
        .accessibilityElement(children: .contain)
    }

    private var dateNavigation: some View {
        HStack(spacing: 4) {
            stepButton(-1)
            Button {
                showingCalendar = true
            } label: {
                ViewThatFits(in: .horizontal) {
                    Text(dateLabel).fixedSize()
                    Text(shortDateLabel).minimumScaleFactor(0.8)
                }
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 140, height: 30)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Choose a date · \(dateLabel)")
            .popover(isPresented: $showingCalendar) {
                UsageCalendar(selected: selected, now: now, networkFilter: networkFilter,
                              onAllTime: onAllTime, onSelect: onSelect, applyFilter: applyFilter)
            }
            stepButton(1)
                .disabled(interval.end > now)
        }
    }

    private var isRange: Bool { networkFilter != nil && networkFilter?.calendarPeriod == nil }

    private var shortDateLabel: String {
        guard selected.unit == .week || isRange,
              networkFilter != .allTime else { return dateLabel }
        let style = Date.FormatStyle().day().month(.twoDigits).year(.twoDigits)
        return interval.start.formatted(style) + "–" + interval.end.addingTimeInterval(-1).formatted(style)
    }

    private var unitPicker: some View {
        let unit = networkFilter == nil ? selected.unit : networkFilter?.calendarPeriod?.unit
        return Menu {
            Picker("Usage period", selection: Binding(
                get: { unit },
                set: { value in
                    guard let value else { return }
                    onSelect(UsageSelection(value, date: selected.date(at: now, calendar: calendar),
                                            now: now, calendar: calendar))
                }
            )) {
                ForEach(UsageSelection.Unit.allCases, id: \.self) { item in
                    Text(item.rawValue).tag(Optional(item))
                }
                if unit == nil {
                    Text("Range").tag(UsageSelection.Unit?.none)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Text(unit?.rawValue ?? "Range")
                .padding(.leading, 14)
                .frame(width: 104, height: 34, alignment: .leading)
                .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .overlay(alignment: .trailing) {
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.primary)
                .drawingGroup()
                .padding(.trailing, 14)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
        .accessibilityLabel("Usage period")
        .accessibilityValue(unit?.rawValue ?? "Range")
    }

    private func stepButton(_ direction: Int) -> some View {
        let label = (direction < 0 ? "Previous " : "Next ") + (isRange ? "range" : selected.unit.rawValue.lowercased())
        return Button {
            if isRange {
                if let next = networkFilter?.shiftedRange(by: direction, at: now, calendar: calendar) {
                    applyFilter?(next)
                }
            } else {
                onSelect(selected.stepping(by: direction, now: now, calendar: calendar))
            }
        } label: {
            Label(label, systemImage: direction < 0 ? "chevron.left" : "chevron.right")
                .labelStyle(.iconOnly)
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .disabled(networkFilter == .allTime)
        .help(label)
    }

}

private extension View {
    @ViewBuilder
    func rangePill(width: CGFloat) -> some View {
        let pill = frame(width: width, height: 34)
        if #available(macOS 26, *) {
            pill.glassEffect(.regular, in: .capsule)
        } else {
            pill.background(.regularMaterial, in: Capsule())
        }
    }
}

extension View {
    func usageToolbar(
        selected: UsageSelection,
        status: NetworkStatus,
        onSelect: @escaping (UsageSelection) -> Void,
        onAllTime: (() -> Void)? = nil
    ) -> some View {
        modifier(UsageToolbar(selected: selected, status: status, onSelect: onSelect, onAllTime: onAllTime))
    }
}

private struct UsageToolbar: ViewModifier {
    let selected: UsageSelection
    let status: NetworkStatus
    let onSelect: (UsageSelection) -> Void
    var onAllTime: (() -> Void)? = nil
    @State private var change = DateChange()
    @Environment(\.calendar) private var calendar

    func body(content: Content) -> some View {
        content
            .environment(\.dateChange, change)
            .toolbar {
                if #available(macOS 26, *) {
                    dateItem.sharedBackgroundVisibility(.hidden)
                } else {
                    dateItem
                }
            }
    }

    private var dateItem: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            if status.storage == .liveOnly {
                Text("Today").foregroundStyle(.secondary)
            } else {
                RangeSelector(
                    selected: selected,
                    now: status.periodReferenceDate,
                    onSelect: { next in
                        if !RoundtripMotion.keyboardEvent {
                            change.select(from: selected, to: next, now: status.periodReferenceDate, calendar: calendar)
                        }
                        onSelect(next)
                    },
                    onAllTime: onAllTime
                )
            }
        }
    }
}
