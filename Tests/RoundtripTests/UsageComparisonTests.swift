import Foundation
import XCTest
@testable import RoundtripCore

final class UsageComparisonTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ string: String) -> Date {
        ISO8601DateFormatter().date(from: string)!
    }

    func testPartialDayComparesCompleteMinutesOnly() throws {
        let now = date("2024-03-01T10:15:57Z")
        let day = UsageSelection.today.interval(at: now, calendar: calendar)
        let pair = try XCTUnwrap(UsageComparison(interval: day, unit: .day, now: now, calendar: calendar))
        XCTAssertEqual(pair.current.end, date("2024-03-01T10:15:00Z"))
        XCTAssertEqual(pair.previous.end, date("2024-02-29T10:15:00Z"))
        XCTAssertNil(UsageComparison(interval: day, unit: .day, now: day.start + 59, calendar: calendar))
    }

    func testShorterPriorMonthAndFullCalendarMonths() throws {
        let march = UsageSelection(.month).interval(at: date("2024-03-15T12:00:00Z"), calendar: calendar)
        let partial = try XCTUnwrap(UsageComparison(interval: march, unit: .month,
                                                    now: date("2024-03-15T12:00:00Z"), calendar: calendar))
        XCTAssertEqual(partial.previous.end, date("2024-02-15T12:00:00Z"))
        XCTAssertNil(UsageComparison(interval: march, unit: .month, now: march.end - 60, calendar: calendar))
        let full = try XCTUnwrap(UsageComparison(interval: march, unit: .month, now: march.end, calendar: calendar))
        XCTAssertEqual(full.current.duration, 31 * 86400)
        XCTAssertEqual(full.previous.duration, 29 * 86400)
        XCTAssertEqual(full.previous.end, full.current.start)
    }

    func testDSTUsesElapsedSecondsAndFullLocalDays() throws {
        var local = calendar
        local.timeZone = TimeZone(identifier: "America/New_York")!
        let now = date("2024-03-10T16:00:00Z")
        let day = UsageSelection.today.interval(at: now, calendar: local)
        let pair = try XCTUnwrap(UsageComparison(interval: day, unit: .day, now: now, calendar: local))
        XCTAssertEqual(pair.previous.duration, 11 * 3600)
        XCTAssertEqual(pair.previous.duration, pair.current.duration)
        let full = try XCTUnwrap(UsageComparison(interval: day, unit: .day, now: day.end, calendar: local))
        XCTAssertEqual(full.current.duration, 23 * 3600)
        let fall = UsageSelection.today.interval(at: date("2024-11-03T14:00:00Z"), calendar: local)
        XCTAssertNil(UsageComparison(interval: fall, unit: .day, now: fall.end - 60, calendar: local))
        XCTAssertEqual(UsageComparison(interval: fall, unit: .day, now: fall.end, calendar: local)?.current.duration, 25 * 3600)
    }

    private let network = NetworkConnection(identifier: "wifi:a", displayName: "A", interfaceName: "en0")
    private let day = Date(timeIntervalSince1970: 86400)
    private var pair: UsageComparison {
        UsageComparison(interval: DateInterval(start: day, duration: 86400), unit: .day, now: day + 75, calendar: calendar)!
    }

    private func recordMinute(_ store: UsageStore, start: Date, bytes: UInt64, reset: Bool = false) throws {
        let session = UsageSession(connection: network, startedAt: start)
        for offset in [0, 15, 30, 45, 60] {
            let delta = InterfaceCounters(receivedBytes: offset == 15 ? bytes : 0, sentBytes: 0)
            let event = AccountingEvent(delta: delta, activeSession: session, startedNewSession: offset == 0,
                                        resetBaseline: reset && offset == 30)
            let time = start + Double(offset)
            try store.record(event: event, observedAt: time, bucketStart: UsageAggregator.bucketStart(for: time, calendar: calendar))
        }
    }

    private func withStore(_ test: (UsageStore, URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("test.sqlite")
        try test(UsageStore(databaseURL: url), url)
    }

    func testComparisonRequiresContinuousCoverageAndSurvivesReopen() throws {
        try withStore { store, url in
            try recordMinute(store, start: pair.previous.start, bytes: 100)
            XCTAssertNil(try store.relativeChange(pair))
            try recordMinute(store, start: day, bytes: 125)
            XCTAssertEqual(try store.relativeChange(pair), 0.25)
            XCTAssertEqual(try UsageStore(databaseURL: url).relativeChange(pair, networkIdentifier: network.id), 0.25)
            XCTAssertNil(try store.relativeChange(pair, networkIdentifier: "wifi:b"))
            try store.clearUsage(in: pair.current)
            XCTAssertNil(try store.relativeChange(pair))
            XCTAssertEqual(try store.latestActivity(through: day + 90), pair.previous.start)
            try store.clearHistory()
            XCTAssertNil(try store.latestActivity(through: day + 90))
        }
    }

    func testZeroDenominatorAndCounterResetSuppressChanges() throws {
        try withStore { store, _ in
            try recordMinute(store, start: pair.previous.start, bytes: 0)
            try recordMinute(store, start: day, bytes: 100)
            XCTAssertNil(try store.relativeChange(pair))
            try store.clearHistory()
            try recordMinute(store, start: pair.previous.start, bytes: 100)
            try recordMinute(store, start: day, bytes: 125, reset: true)
            XCTAssertNil(try store.relativeChange(pair))
        }
    }

    func testSamplingGapDoesNotCountAsCoverage() throws {
        try withStore { store, _ in
            try recordMinute(store, start: pair.previous.start, bytes: 100)
            let session = UsageSession(connection: network, startedAt: day)
            for seconds in [0, 15, 60] {
                let event = AccountingEvent(delta: InterfaceCounters(receivedBytes: 10, sentBytes: 0), activeSession: session)
                let time = day + Double(seconds)
                try store.record(event: event, observedAt: time, bucketStart: UsageAggregator.bucketStart(for: time, calendar: calendar))
            }
            XCTAssertNil(try store.relativeChange(pair))
        }
    }

    func testLegacyMigrationPreservesTotalsWithoutInferringCoverage() throws {
        try withStore { store, url in
            try recordMinute(store, start: pair.previous.start, bytes: 100)
            try recordMinute(store, start: day, bytes: 125)
            let db = try SQLiteDatabase(url: url)
            try db.execute("DROP TABLE usage_coverage")
            try db.execute("DELETE FROM schema_migrations WHERE version = 2")
            let migrated = try UsageStore(databaseURL: url)
            XCTAssertEqual(try migrated.summary(in: pair.current).totalBytes, 125)
            XCTAssertEqual(try migrated.sessions().count, 2)
            XCTAssertNil(try migrated.relativeChange(pair))
        }
    }

    func testBreakdownReconcilesBeforeRoundingAndActivityIsScoped() throws {
        XCTAssertNil(UsageAggregator.share(0, of: 0))
        try withStore { store, _ in
            for i in 1...3 {
                let remote = NetworkConnection(identifier: "network-\(i)", displayName: "Office", interfaceName: "en0")
                let time = day + Double(i * 60)
                let session = UsageSession(connection: remote, startedAt: time)
                let event = AccountingEvent(delta: InterfaceCounters(receivedBytes: 1, sentBytes: 0), activeSession: session)
                try store.record(event: event, observedAt: time, bucketStart: time)
            }
            let range = DateInterval(start: day, duration: 240)
            let total = try store.summary(in: range).totalBytes
            let usages = try store.networkUsages(in: range)
            XCTAssertEqual(usages.reduce(0) { $0 + $1.summary.totalBytes }, total)
            let shares = usages.compactMap { UsageAggregator.share($0.summary.totalBytes, of: total) }
            XCTAssertEqual(shares.reduce(0, +), 1, accuracy: 1e-12)
            XCTAssertEqual(try store.latestActivity(through: range.end), day + 180)
            XCTAssertEqual(try store.latestActivity(through: range.end, networkIdentifier: "network-1"), day + 60)
            XCTAssertNil(try store.latestActivity(through: range.end, networkIdentifier: "other"))
        }
    }
}
