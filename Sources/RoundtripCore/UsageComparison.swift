import Foundation

/// Current periods compare complete minutes of elapsed time, even across DST.
/// Completed periods use both full calendar intervals, regardless of length.
public struct UsageComparison: Equatable, Sendable {
    public let current: DateInterval
    public let previous: DateInterval
    public let partial: Bool

    public init?(interval: DateInterval, unit: UsageSelection.Unit, now: Date, calendar: Calendar) {
        guard let prior = calendar.dateInterval(of: unit.component, for: interval.start.addingTimeInterval(-1)) else {
            return nil
        }
        partial = now < interval.end
        if partial {
            let elapsed = UsageAggregator.bucketStart(for: now, calendar: calendar).timeIntervalSince(interval.start)
            // A shorter prior month or day cannot supply the same amount of time.
            guard elapsed > 0, elapsed <= prior.duration else { return nil }
            current = DateInterval(start: interval.start, duration: elapsed)
            previous = DateInterval(start: prior.start, duration: elapsed)
        } else {
            current = interval
            previous = prior
        }
    }
}

public extension UsageAggregator {
    static func share(_ bytes: UInt64, of total: UInt64) -> Double? {
        guard total > 0, bytes <= total else { return nil }
        return Double(bytes) / Double(total)
    }
}
