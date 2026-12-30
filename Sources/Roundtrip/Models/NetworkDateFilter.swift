import Foundation
import RoundtripCore

enum NetworkDateFilter: Equatable {
    case allTime
    case period(UsageSelection)
    case lastSevenDays
    case lastThreeYears
    case custom(DateInterval)

    static let today = Self.period(.today)

    var calendarPeriod: UsageSelection? {
        if case .period(let selection) = self { return selection }
        return nil
    }

    func interval(at now: Date, calendar: Calendar = .current) -> DateInterval {
        switch self {
        case .allTime: return DateInterval(start: .distantPast, end: .distantFuture)
        case .period(let period): return period.interval(at: now, calendar: calendar)
        case .custom(let range): return range
        case .lastSevenDays, .lastThreeYears:
            let today = UsageSelection.today.interval(at: now, calendar: calendar)
            let start = self == .lastSevenDays
                ? calendar.date(byAdding: .day, value: -7, to: today.end)
                : calendar.date(byAdding: .year, value: -3, to: today.end)
            return DateInterval(start: start ?? today.start, end: today.end)
        }
    }

    func title(at now: Date, calendar: Calendar = .current) -> String {
        switch self {
        case .allTime: return "All Time"
        case .lastSevenDays: return "Last 7 days"
        case .lastThreeYears: return "Last 3 years"
        case .period(let period):
            if period.followsCurrent {
                switch period.unit {
                case .day: return "Today"
                case .week: return "This week"
                case .month: return "This month"
                }
            }
            if period == UsageSelection(preset: .lastMonth, now: now, calendar: calendar) { return "Last month" }
        case .custom: break
        }
        let range = interval(at: now, calendar: calendar)
        let last = range.end.addingTimeInterval(-1)
        if calendar.isDate(range.start, inSameDayAs: last) {
            return range.start.formatted(date: .abbreviated, time: .omitted)
        }
        return (range.start..<last).formatted(.interval.day().month(.abbreviated).year())
    }
}

extension NetworkDateFilter {
    // Advance by calendar days so a custom span keeps its length across DST.
    func shiftedRange(by direction: Int, at now: Date, calendar: Calendar) -> NetworkDateFilter? {
        guard self != .allTime, calendarPeriod == nil else { return nil }
        let range = interval(at: now, calendar: calendar)
        guard let length = calendar.dateComponents([.day], from: range.start, to: range.end).day,
              let proposed = calendar.date(byAdding: .day, value: direction * length, to: range.end) else { return nil }
        let end = min(proposed, UsageSelection.today.interval(at: now, calendar: calendar).end)
        guard let start = calendar.date(byAdding: .day, value: -length, to: end) else { return nil }
        return .custom(DateInterval(start: start, end: end))
    }
}
