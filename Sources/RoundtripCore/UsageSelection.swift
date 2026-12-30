import Foundation

/// A current period follows the clock. A historical selection keeps its local
/// calendar date even when the system time zone changes.
public struct UsageSelection: Equatable, Sendable {
    public enum Unit: String, CaseIterable, Sendable {
        case day = "Day"
        case week = "Week"
        case month = "Month"

        var component: Calendar.Component {
            switch self {
            case .day: .day
            case .week: .weekOfYear
            case .month: .month
            }
        }

        public var granularity: UsageChartGranularity {
            self == .day ? .hourly : .daily
        }
    }

    public let unit: Unit
    private let anchor: DateComponents?
    public var followsCurrent: Bool { anchor == nil }

    public init(_ unit: Unit, date: Date? = nil, now: Date = Date(), calendar: Calendar = .current) {
        self.unit = unit
        if let date, calendar.compare(date, to: now, toGranularity: unit.component) == .orderedAscending {
            anchor = calendar.dateComponents([.era, .year, .month, .day], from: date)
        } else {
            anchor = nil
        }
    }

    public init(preset: UsagePeriod, now: Date = Date(), calendar: Calendar = .current) {
        let unit: Unit
        switch preset {
        case .today, .yesterday: unit = .day
        case .thisWeek, .lastWeek: unit = .week
        case .thisMonth, .lastMonth: unit = .month
        }
        let start = UsageAggregator.range(for: preset, now: now, calendar: calendar).start
        self.init(unit, date: start, now: now, calendar: calendar)
    }

    public static let today = UsageSelection(.day)

    public func date(at now: Date, calendar: Calendar) -> Date {
        guard let anchor, let date = calendar.date(from: anchor) else { return now }
        return min(date, now)
    }

    public func interval(at now: Date, calendar: Calendar) -> DateInterval {
        let date = date(at: now, calendar: calendar)
        return calendar.dateInterval(of: unit.component, for: date)
            ?? UsageAggregator.range(for: .today, now: date, calendar: calendar)
    }

    public func stepping(by count: Int, now: Date, calendar: Calendar) -> UsageSelection {
        let start = interval(at: now, calendar: calendar).start
        guard let next = calendar.date(byAdding: unit.component, value: count, to: start) else { return self }
        return UsageSelection(unit, date: next, now: now, calendar: calendar)
    }
}
