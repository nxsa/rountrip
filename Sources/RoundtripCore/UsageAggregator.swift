import Foundation

public enum UsagePeriod: String, CaseIterable, Codable, Hashable, Sendable {
    case today
    case yesterday
    case thisWeek
    case lastWeek
    case thisMonth
    case lastMonth

    public var title: String {
        switch self {
        case .today: "Today"
        case .yesterday: "Yesterday"
        case .thisWeek: "This Week"
        case .lastWeek: "Last Week"
        case .thisMonth: "This Month"
        case .lastMonth: "Last Month"
        }
    }

    public var shortTitle: String {
        switch self {
        case .today: "Today"
        case .thisWeek: "Week"
        case .thisMonth: "Month"
        default: title
        }
    }
}

public enum UsageChartGranularity: Hashable, Sendable {
    case hourly
    case daily
    case weekly
}

public enum UsageAggregator {
    public static func range(
        for period: UsagePeriod,
        now: Date = Date(),
        calendar: Calendar = .current,
        statsRolloverDay: Int = 1
    ) -> DateInterval {
        let rolloverDay = max(statsRolloverDay, 1)
        switch period {
        case .today:
            return dayRange(containing: now, calendar: calendar)
        case .yesterday:
            let today = dayRange(containing: now, calendar: calendar)
            let start = calendar.date(byAdding: .day, value: -1, to: today.start)!
            return DateInterval(start: start, end: today.start)
        case .thisWeek:
            return calendar.dateInterval(of: .weekOfYear, for: now) ?? dayRange(containing: now, calendar: calendar)
        case .lastWeek:
            let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)
                ?? dayRange(containing: now, calendar: calendar)
            let start = calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeek.start)!
            return DateInterval(start: start, end: thisWeek.start)
        case .thisMonth:
            return monthCycleRange(containing: now, rolloverDay: rolloverDay, calendar: calendar)
                ?? calendar.dateInterval(of: .month, for: now)
                ?? dayRange(containing: now, calendar: calendar)
        case .lastMonth:
            let thisMonth = monthCycleRange(containing: now, rolloverDay: rolloverDay, calendar: calendar)
                ?? calendar.dateInterval(of: .month, for: now)
                ?? dayRange(containing: now, calendar: calendar)
            let shifted = calendar.date(byAdding: .month, value: -1, to: thisMonth.start) ?? thisMonth.start
            let start = cycleDay(rolloverDay, in: shifted, calendar: calendar) ?? shifted
            return DateInterval(start: start, end: thisMonth.start)
        }
    }

    private static func monthCycleRange(
        containing date: Date,
        rolloverDay: Int,
        calendar: Calendar
    ) -> DateInterval? {
        guard rolloverDay > 1,
              let thisAnchor = cycleDay(rolloverDay, in: date, calendar: calendar) else {
            return nil
        }

        let start: Date
        if date >= thisAnchor {
            start = thisAnchor
        } else {
            guard let previousMonth = calendar.date(byAdding: .month, value: -1, to: date) else {
                return nil
            }
            start = cycleDay(rolloverDay, in: previousMonth, calendar: calendar) ?? thisAnchor
        }
        guard let nextAnchorBase = calendar.date(byAdding: .month, value: 1, to: start) else {
            return nil
        }
        let end = cycleDay(rolloverDay, in: nextAnchorBase, calendar: calendar) ?? nextAnchorBase
        guard end > start else { return nil }
        return DateInterval(start: start, end: end)
    }

    private static func cycleDay(_ day: Int, in date: Date, calendar: Calendar) -> Date? {
        var components = calendar.dateComponents([.year, .month], from: date)
        let lastDay = calendar.range(of: .day, in: .month, for: date)?.count ?? 28
        components.day = min(max(day, 1), lastDay)
        return calendar.date(from: components)
    }

    public static func bucketStart(for date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .minute, for: date)?.start ?? date
    }

    public static func summarize(
        buckets: [UsageBucket],
        in interval: DateInterval,
        networkIdentifier: String? = nil
    ) -> UsageSummary {
        buckets.reduce(into: UsageSummary()) { summary, bucket in
            guard interval.contains(bucket.startedAt),
                  networkIdentifier == nil || bucket.networkIdentifier == networkIdentifier else {
                return
            }
            summary.add(InterfaceCounters(
                receivedBytes: bucket.downloadedBytes,
                sentBytes: bucket.uploadedBytes
            ))
        }
    }

    public static func chartGranularity(for period: UsagePeriod) -> UsageChartGranularity {
        switch period {
        case .today, .yesterday:
            .hourly
        case .thisWeek, .lastWeek, .thisMonth, .lastMonth:
            .daily
        }
    }

    public static func overviewChartGranularity(for period: UsagePeriod) -> UsageChartGranularity {
        switch period {
        case .today, .yesterday:
            .hourly
        case .thisWeek, .lastWeek, .thisMonth, .lastMonth:
            .daily
        }
    }

    public static func chartPoints(
        from buckets: [UsageBucket],
        in interval: DateInterval,
        networkIdentifier: String? = nil,
        granularity: UsageChartGranularity,
        calendar: Calendar = .current
    ) -> [UsageChartPoint] {
        var summaries: [Date: UsageSummary] = [:]

        for bucket in buckets {
            guard interval.contains(bucket.startedAt),
                  networkIdentifier == nil || bucket.networkIdentifier == networkIdentifier else {
                continue
            }

            let dateComponent: Calendar.Component
            switch granularity {
            case .hourly: dateComponent = .hour
            case .daily: dateComponent = .day
            case .weekly: dateComponent = .weekOfYear
            }
            let pointDate = calendar.dateInterval(of: dateComponent, for: bucket.startedAt)?.start
                ?? bucket.startedAt
            var summary = summaries[pointDate] ?? UsageSummary()
            summary.add(InterfaceCounters(
                receivedBytes: bucket.downloadedBytes,
                sentBytes: bucket.uploadedBytes
            ))
            summaries[pointDate] = summary
        }

        return summaries
            .sorted { $0.key < $1.key }
            .map { UsageChartPoint(date: $0.key, summary: $0.value) }
    }

    /// Returns one point for every granularity slot in `interval`, including
    /// slots with no recorded usage, so charts always span their full range.
    public static func completeChartPoints(
        from buckets: [UsageBucket],
        in interval: DateInterval,
        networkIdentifier: String? = nil,
        granularity: UsageChartGranularity,
        calendar: Calendar = .current
    ) -> [UsageChartPoint] {
        let grouped = chartPoints(
            from: buckets,
            in: interval,
            networkIdentifier: networkIdentifier,
            granularity: granularity,
            calendar: calendar
        )
        let summaries = Dictionary(uniqueKeysWithValues: grouped.map { ($0.date, $0.summary) })

        let component: Calendar.Component
        switch granularity {
        case .hourly: component = .hour
        case .daily: component = .day
        case .weekly: component = .weekOfYear
        }

        var points: [UsageChartPoint] = []
        var cursor = interval.start
        while cursor < interval.end {
            points.append(UsageChartPoint(
                date: cursor,
                summary: summaries[cursor] ?? UsageSummary()
            ))
            guard let next = calendar.date(byAdding: component, value: 1, to: cursor), next > cursor else {
                break
            }
            cursor = next
        }
        return points
    }

    /// Returns one point for every calendar hour in `interval`, including hours
    /// with no recorded usage. The interval is expected to be a single local
    /// calendar day for the menu bar popover timeline.
    public static func hourlyChartPoints(
        from buckets: [UsageBucket],
        in interval: DateInterval,
        networkIdentifier: String? = nil,
        calendar: Calendar = .current
    ) -> [UsageChartPoint] {
        completeChartPoints(
            from: buckets,
            in: interval,
            networkIdentifier: networkIdentifier,
            granularity: .hourly,
            calendar: calendar
        )
    }

    private static func dayRange(containing date: Date, calendar: Calendar) -> DateInterval {
        calendar.dateInterval(of: .day, for: date)
            ?? DateInterval(start: date, duration: 24 * 60 * 60)
    }
}
