import RoundtripCore
import SwiftUI

struct CalendarMonth {
    let start: Date
    let days: [Date]
    let offset: Int
    let weekdays: [String]

    init(containing date: Date, calendar: Calendar) {
        let first = calendar.dateInterval(of: .month, for: date)!.start
        start = first
        offset = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let symbols = calendar.shortStandaloneWeekdaySymbols
        weekdays = (0..<7).map { symbols[($0 + calendar.firstWeekday - 1) % 7] }
        let count = calendar.range(of: .day, in: .month, for: first)!.count
        days = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
    }
}

struct UsageCalendar: View {
    let selected: UsageSelection
    let now: Date
    let networkFilter: NetworkDateFilter?
    let onAllTime: (() -> Void)?
    let onSelect: (UsageSelection) -> Void
    let applyFilter: ((NetworkDateFilter) -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.layoutDirection) private var direction
    @State private var page: Date
    @State private var start: Date
    @State private var end: Date
    @State private var editingRange: Bool
    @State private var editingEnd = false
    @State private var hovered: Date?
    @FocusState private var focusedDay: Date?

    init(selected: UsageSelection, now: Date, networkFilter: NetworkDateFilter?,
         onAllTime: (() -> Void)?, onSelect: @escaping (UsageSelection) -> Void,
         applyFilter: ((NetworkDateFilter) -> Void)?) {
        self.selected = selected
        self.now = now
        self.networkFilter = networkFilter
        self.onAllTime = onAllTime
        self.onSelect = onSelect
        self.applyFilter = applyFilter
        let range: DateInterval?
        if let networkFilter, networkFilter != .allTime, networkFilter.calendarPeriod == nil {
            range = networkFilter.interval(at: now)
        } else {
            range = nil
        }
        let initial = range?.start ?? selected.date(at: now, calendar: .current)
        _page = State(initialValue: initial)
        _start = State(initialValue: initial)
        _end = State(initialValue: min(now, range?.end.addingTimeInterval(-1) ?? now))
        _editingRange = State(initialValue: range != nil)
    }

    private var customRange: DateInterval? {
        UsageExport.interval(from: start, through: end, calendar: calendar)
    }

    var body: some View {
        let month = CalendarMonth(containing: page, calendar: calendar)
        VStack(spacing: 0) {
            header(month)
                .padding(.bottom, 4)
            if editingRange {
                Picker("Editing date", selection: $editingEnd) {
                    Text("From \(start.formatted(date: .numeric, time: .omitted))").tag(false)
                    Text("To \(end.formatted(date: .numeric, time: .omitted))").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .onChange(of: editingEnd) { page = $0 ? end : start }
                .padding(.bottom, 12)
            }
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    ForEach(0..<7, id: \.self) { column in
                        Text(month.weekdays[column].localizedUppercase)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 48, height: 22)
                            .accessibilityHidden(true)
                    }
                }
                ForEach(0..<((month.offset + month.days.count + 6) / 7), id: \.self) { row in
                    GridRow {
                        ForEach(0..<7, id: \.self) { column in
                            let index = row * 7 + column - month.offset
                            if month.days.indices.contains(index) {
                                dayButton(month.days[index])
                            } else {
                                Color.clear.frame(width: 48, height: 50)
                            }
                        }
                    }
                }
            }
            if editingRange { rangeActions.padding(.top, 12) }
        }
        .frame(width: 336)
        .padding(.horizontal, 17)
        .padding(.vertical, 12)
        .buttonStyle(.automatic)
        .menuStyle(.automatic)
        .controlSize(.regular)
        .onExitCommand { dismiss() }
    }

    private func header(_ month: CalendarMonth) -> some View {
        HStack(spacing: 10) {
            Menu {
                Menu("Go to month") {
                    ForEach(calendar.monthSymbols.indices, id: \.self) { index in
                        Button(calendar.monthSymbols[index]) {
                            if let target = calendar.date(byAdding: .month, value: index + 1 - calendar.component(.month, from: page), to: month.start) {
                                page = min(now, target)
                            }
                        }
                        .disabled(calendar.isDate(page, equalTo: now, toGranularity: .year) && index >= calendar.component(.month, from: now))
                    }
                }
                Menu("Go to year") {
                    ForEach(0..<100, id: \.self) { offset in
                        if let target = calendar.date(byAdding: .year, value: -offset, to: now) {
                            Button(target.formatted(.dateTime.year())) {
                                let years = calendar.component(.year, from: target) - calendar.component(.year, from: page)
                                page = min(now, calendar.date(byAdding: .year, value: years, to: month.start) ?? target)
                            }
                        }
                    }
                }
                Divider()
                Button("Today") { select(.today) }
                if selected.unit != .day && !(networkFilter != nil && selected.unit == .month) {
                    Button("This " + selected.unit.rawValue) { select(UsageSelection(selected.unit)) }
                }
                if let networkFilter {
                    Button("Last 7 days") { choose(.lastSevenDays) }
                    Button("This month") { choose(.period(UsageSelection(.month))) }
                    Button("Last month") { choose(.period(UsageSelection(preset: .lastMonth, now: now, calendar: calendar))) }
                    Button("Last 3 years") { choose(.lastThreeYears) }
                    Divider()
                    Button("Custom period…") { editingRange = true }
                    Button("Reset date filter") { choose(.allTime) }.disabled(networkFilter == .allTime)
                }
                if let onAllTime {
                    Button("All Time") {
                        dismiss()
                        onAllTime()
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(page.formatted(.dateTime.month(.wide).year()))
                        .font(.system(size: 17, weight: .semibold))
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                }
                .frame(height: 30)
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .accessibilityHint("Choose a month, year or preset")
            Spacer(minLength: 0)
            monthButton(-1, from: month.start)
            monthButton(1, from: month.start)
        }
    }

    private func monthButton(_ step: Int, from first: Date) -> some View {
        let target = calendar.date(byAdding: .month, value: step, to: first)
        let label = step < 0 ? "Previous month" : "Next month"
        return Button {
            if let target { page = target }
        } label: {
            Label(label, systemImage: step < 0 ? "chevron.backward" : "chevron.forward")
                .labelStyle(.iconOnly)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 34, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .help(label)
        .disabled(target.map { $0 > now } ?? true)
    }

    private func dayButton(_ date: Date) -> some View {
        let active = calendar.isDate(date, inSameDayAs: editingEnd ? end : start)
        let today = calendar.isDate(date, inSameDayAs: now)
        let inRange = editingRange && date >= calendar.startOfDay(for: start) && date <= end
        return Button {
            if editingRange {
                if editingEnd {
                    end = date
                } else {
                    start = date
                    end = date
                    editingEnd = true
                }
            } else {
                select(UsageSelection(selected.unit, date: date, now: now, calendar: calendar))
            }
        } label: {
            Text(calendar.component(.day, from: date).formatted())
                .font(.system(size: 20, weight: active ? .medium : .regular))
                .foregroundStyle(active || today ? Color.accentColor : Color.primary)
                .frame(width: 44, height: 44)
                .background {
                    if active {
                        Circle().fill(Color.accentColor.opacity(0.15))
                    } else if hovered == date {
                        Circle().fill(RoundtripPalette.control)
                    } else if inRange {
                        Circle().fill(Color.accentColor.opacity(0.07))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(date > now)
        .focused($focusedDay, equals: date)
        .onMoveCommand { move($0, from: date) }
        .onHover { inside in
            if inside && date <= now { hovered = date }
            else if hovered == date { hovered = nil }
        }
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityAddTraits(active ? .isSelected : [])
        .frame(width: 48, height: 50)
    }

    private func move(_ command: MoveCommandDirection, from date: Date) {
        let delta: Int
        switch command {
        case .up: delta = -7
        case .down: delta = 7
        case .left: delta = direction == .leftToRight ? -1 : 1
        case .right: delta = direction == .leftToRight ? 1 : -1
        default: return
        }
        guard let next = calendar.date(byAdding: .day, value: delta, to: date), next <= now else { return }
        page = next
        focusedDay = next
    }

    private func select(_ period: UsageSelection) {
        dismiss()
        onSelect(period)
    }

    private func choose(_ filter: NetworkDateFilter) {
        dismiss()
        applyFilter?(filter)
    }

    private var rangeActions: some View {
        VStack(spacing: 8) {
            if customRange == nil {
                Text("End date must be on or after the start date.").font(.caption).foregroundStyle(.red)
            }
            HStack {
                Button("Reset") { choose(.allTime) }.help("Remove date filter")
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply") {
                    if let customRange { choose(.custom(customRange)) }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(customRange == nil)
            }
        }
    }
}
