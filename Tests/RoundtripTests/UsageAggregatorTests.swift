import Foundation
import XCTest
@testable import RoundtripCore

final class UsageAggregatorTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        return calendar
    }

    func testCalendarPeriodsUseExpectedBoundaries() {
        let now = date("2024-03-13T15:30:00Z")

        let today = UsageAggregator.range(for: .today, now: now, calendar: calendar)
        let yesterday = UsageAggregator.range(for: .yesterday, now: now, calendar: calendar)
        let thisWeek = UsageAggregator.range(for: .thisWeek, now: now, calendar: calendar)
        let lastWeek = UsageAggregator.range(for: .lastWeek, now: now, calendar: calendar)
        let thisMonth = UsageAggregator.range(for: .thisMonth, now: now, calendar: calendar)
        let lastMonth = UsageAggregator.range(for: .lastMonth, now: now, calendar: calendar)

        XCTAssertEqual(today.start, date("2024-03-13T00:00:00Z"))
        XCTAssertEqual(today.end, date("2024-03-14T00:00:00Z"))
        XCTAssertEqual(yesterday.start, date("2024-03-12T00:00:00Z"))
        XCTAssertEqual(thisWeek.start, date("2024-03-11T00:00:00Z"))
        XCTAssertEqual(lastWeek.start, date("2024-03-04T00:00:00Z"))
        XCTAssertEqual(lastWeek.end, thisWeek.start)
        XCTAssertEqual(thisMonth.start, date("2024-03-01T00:00:00Z"))
        XCTAssertEqual(lastMonth.start, date("2024-02-01T00:00:00Z"))
        XCTAssertEqual(lastMonth.end, thisMonth.start)
    }

    func testTodayUsesTheCalendarTimeZoneAtMidnight() {
        var lagosCalendar = calendar
        lagosCalendar.timeZone = TimeZone(identifier: "Africa/Lagos")!
        let justBeforeMidnight = date("2024-03-13T22:59:59Z")
        let justAfterMidnight = date("2024-03-13T23:00:01Z")

        XCTAssertEqual(
            UsageAggregator.range(for: .today, now: justBeforeMidnight, calendar: lagosCalendar).start,
            date("2024-03-12T23:00:00Z")
        )
        XCTAssertEqual(
            UsageAggregator.range(for: .today, now: justAfterMidnight, calendar: lagosCalendar).start,
            date("2024-03-13T23:00:00Z")
        )
        XCTAssertNotEqual(
            UsageAggregator.range(for: .today, now: justBeforeMidnight, calendar: lagosCalendar).start,
            UsageAggregator.range(for: .today, now: date("2024-03-14T23:00:01Z"), calendar: lagosCalendar).start
        )
    }

    func testHourlyAverageUsesOnlyElapsedTimeInCurrentPeriods() {
        let now = date("2024-03-13T06:00:00Z")
        XCTAssertEqual(UsageAggregator.averageBytesPerHour(6_000, for: .today, now: now, calendar: calendar), 1_000)
        XCTAssertEqual(UsageAggregator.averageBytesPerHour(6_000, for: .yesterday, now: now, calendar: calendar), 250)
        XCTAssertEqual(UsageAggregator.averageBytesPerHour(54_000, for: .thisWeek, now: now, calendar: calendar), 1_000)
        XCTAssertEqual(
            UsageAggregator.averageBytesPerHour(600, for: .today, now: date("2024-03-13T00:30:00Z"), calendar: calendar),
            1_200
        )
        XCTAssertNil(UsageAggregator.averageBytesPerHour(0, for: .today, now: date("2024-03-13T00:00:00Z"), calendar: calendar))
    }

    func testAllCalendarPeriodsHaveSelectableTitles() {
        XCTAssertEqual(
            UsagePeriod.allCases.map(\.title),
            ["Today", "Yesterday", "This Week", "Last Week", "This Month", "Last Month"]
        )
        XCTAssertEqual(UsagePeriod.today.shortTitle, "Today")
        XCTAssertEqual(UsagePeriod.thisWeek.shortTitle, "Week")
        XCTAssertEqual(UsagePeriod.thisMonth.shortTitle, "Month")
    }

    func testSummaryFiltersBucketsByDateAndNetwork() {
        let interval = DateInterval(
            start: date("2024-03-13T00:00:00Z"),
            end: date("2024-03-14T00:00:00Z")
        )
        let buckets = [
            UsageBucket(
                networkIdentifier: "wifi-a",
                startedAt: date("2024-03-13T10:00:00Z"),
                downloadedBytes: 100,
                uploadedBytes: 10
            ),
            UsageBucket(
                networkIdentifier: "wifi-b",
                startedAt: date("2024-03-13T11:00:00Z"),
                downloadedBytes: 50,
                uploadedBytes: 5
            ),
            UsageBucket(
                networkIdentifier: "wifi-a",
                startedAt: date("2024-03-14T01:00:00Z"),
                downloadedBytes: 999,
                uploadedBytes: 999
            )
        ]

        XCTAssertEqual(
            UsageAggregator.summarize(buckets: buckets, in: interval),
            UsageSummary(downloadedBytes: 150, uploadedBytes: 15)
        )
        XCTAssertEqual(
            UsageAggregator.summarize(buckets: buckets, in: interval, networkIdentifier: "wifi-a"),
            UsageSummary(downloadedBytes: 100, uploadedBytes: 10)
        )
    }

    func testChartPointsGroupBucketsAtSelectedGranularity() {
        let interval = UsageAggregator.range(
            for: .today,
            now: date("2024-03-13T15:30:00Z"),
            calendar: calendar
        )
        let buckets = [
            UsageBucket(
                networkIdentifier: "wifi-a",
                startedAt: date("2024-03-13T10:02:00Z"),
                downloadedBytes: 100,
                uploadedBytes: 10
            ),
            UsageBucket(
                networkIdentifier: "wifi-a",
                startedAt: date("2024-03-13T10:45:00Z"),
                downloadedBytes: 50,
                uploadedBytes: 5
            ),
            UsageBucket(
                networkIdentifier: "wifi-a",
                startedAt: date("2024-03-13T11:01:00Z"),
                downloadedBytes: 20,
                uploadedBytes: 2
            )
        ]

        let points = UsageAggregator.chartPoints(
            from: buckets,
            in: interval,
            networkIdentifier: "wifi-a",
            granularity: .hourly,
            calendar: calendar
        )

        XCTAssertEqual(points.count, 2)
        XCTAssertEqual(points[0].date, date("2024-03-13T10:00:00Z"))
        XCTAssertEqual(points[0].summary, UsageSummary(downloadedBytes: 150, uploadedBytes: 15))
        XCTAssertEqual(points[1].date, date("2024-03-13T11:00:00Z"))
        XCTAssertEqual(points[1].summary, UsageSummary(downloadedBytes: 20, uploadedBytes: 2))
    }

    func testHourlyChartPointsFillEveryHourWithZeroUsage() {
        let interval = UsageAggregator.range(
            for: .today,
            now: date("2024-03-13T15:30:00Z"),
            calendar: calendar
        )
        let buckets = [
            UsageBucket(
                networkIdentifier: "wifi-a",
                startedAt: date("2024-03-13T10:02:00Z"),
                downloadedBytes: 100,
                uploadedBytes: 10
            ),
            UsageBucket(
                networkIdentifier: "wifi-b",
                startedAt: date("2024-03-13T11:01:00Z"),
                downloadedBytes: 20,
                uploadedBytes: 2
            )
        ]

        let points = UsageAggregator.hourlyChartPoints(
            from: buckets,
            in: interval,
            calendar: calendar
        )

        XCTAssertEqual(points.count, 24)
        XCTAssertEqual(points.first?.date, date("2024-03-13T00:00:00Z"))
        XCTAssertEqual(points[9].summary, UsageSummary())
        XCTAssertEqual(points[10].summary, UsageSummary(downloadedBytes: 100, uploadedBytes: 10))
        XCTAssertEqual(points[11].summary, UsageSummary(downloadedBytes: 20, uploadedBytes: 2))
        XCTAssertEqual(points[23].summary, UsageSummary())
    }

    func testShortcutsResolveAndOnlyCurrentRangesRollForward() {
        let now = date("2024-03-31T12:00:00Z")
        let tomorrow = date("2024-04-01T01:00:00Z")
        for preset in UsagePeriod.allCases {
            let selection = UsageSelection(preset: preset, now: now, calendar: calendar)
            let expected = UsageAggregator.range(for: preset, now: now, calendar: calendar)
            XCTAssertEqual(selection.interval(at: now, calendar: calendar), expected)
            let current = [.today, .thisWeek, .thisMonth].contains(preset)
            XCTAssertEqual(selection.followsCurrent, current)
            XCTAssertEqual(selection.interval(at: tomorrow, calendar: calendar),
                           current ? UsageAggregator.range(for: preset, now: tomorrow, calendar: calendar) : expected)
        }
    }

    func testMonthStepsAcrossLeapDayAndCannotAdvancePastCurrent() {
        let now = date("2024-03-31T12:00:00Z")
        let march = UsageSelection(.month)
        let february = march.stepping(by: -1, now: now, calendar: calendar)
        let interval = february.interval(at: now, calendar: calendar)
        XCTAssertEqual(interval.start, date("2024-02-01T00:00:00Z"))
        XCTAssertEqual(interval.duration, 29 * 86400)
        XCTAssertEqual(february.stepping(by: 1, now: now, calendar: calendar), march)
        XCTAssertEqual(march.stepping(by: 1, now: now, calendar: calendar), march)
    }

    func testWeekStartAndLocalDateSurviveTimeZoneChange() {
        let now = date("2024-03-31T12:00:00Z")
        let anchor = date("2024-03-13T01:00:00Z")
        let week = UsageSelection(.week, date: anchor, now: now, calendar: calendar)
        XCTAssertEqual(week.interval(at: now, calendar: calendar).start, date("2024-03-11T00:00:00Z"))
        var western = calendar
        western.firstWeekday = 1
        western.timeZone = TimeZone(identifier: "America/New_York")!
        XCTAssertEqual(week.interval(at: now, calendar: western).start, date("2024-03-10T05:00:00Z"))
        let day = UsageSelection(.day, date: anchor, now: now, calendar: calendar)
        XCTAssertEqual(day.interval(at: now, calendar: western).start, date("2024-03-13T04:00:00Z"))
    }

    func testDaylightSavingAndExclusiveEndAcrossBothTransitions() {
        var local = calendar
        local.timeZone = TimeZone(identifier: "America/New_York")!
        let now = date("2024-12-01T10:00:00Z")
        for (timestamp, hours) in [("2024-03-10T12:00:00Z", 23), ("2024-11-03T12:00:00Z", 25)] {
            let day = UsageSelection(.day, date: date(timestamp), now: now, calendar: local)
            let interval = day.interval(at: now, calendar: local)
            let next = day.stepping(by: 1, now: now, calendar: local).interval(at: now, calendar: local)
            XCTAssertEqual(next.start, interval.end)
            let bucket = UsageBucket(networkIdentifier: "a", startedAt: interval.end, downloadedBytes: 77)
            XCTAssertEqual(UsageAggregator.summarize(buckets: [bucket], in: interval).totalBytes, 0)
            XCTAssertEqual(UsageAggregator.summarize(buckets: [bucket], in: next).totalBytes, 77)
            XCTAssertTrue(UsageAggregator.chartPoints(from: [bucket], in: interval, granularity: .hourly, calendar: local).isEmpty)
            let points = UsageAggregator.hourlyChartPoints(from: [], in: interval, calendar: local)
            XCTAssertEqual(Set(points.map(\.date)).count, hours)
        }
    }

    private func date(_ value: String) -> Date {
        ISO8601DateFormatter().date(from: value)!
    }
}
