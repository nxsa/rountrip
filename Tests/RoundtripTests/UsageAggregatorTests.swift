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

    func testMonthRangesHonorStatsRolloverDay() throws {
        let beforeAnchor = date("2024-03-10T15:00:00Z")
        let afterAnchor = date("2024-03-20T15:00:00Z")

        let beforeWindow = UsageAggregator.range(
            for: .thisMonth,
            now: beforeAnchor,
            calendar: calendar,
            statsRolloverDay: 15
        )
        let afterWindow = UsageAggregator.range(
            for: .thisMonth,
            now: afterAnchor,
            calendar: calendar,
            statsRolloverDay: 15
        )

        XCTAssertEqual(beforeWindow.start, date("2024-02-15T00:00:00Z"))
        XCTAssertEqual(beforeWindow.end, date("2024-03-15T00:00:00Z"))
        XCTAssertEqual(afterWindow.start, date("2024-03-15T00:00:00Z"))
        XCTAssertEqual(afterWindow.end, date("2024-04-15T00:00:00Z"))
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

    private func date(_ value: String) -> Date {
        ISO8601DateFormatter().date(from: value)!
    }
}
