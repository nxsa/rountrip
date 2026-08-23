import Foundation
import XCTest
@testable import RoundtripCore

final class UsageStoreTests: XCTestCase {
    private var databaseURL: URL!
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    override func setUpWithError() throws {
        databaseURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("RoundtripTests-\(UUID().uuidString)")
            .appendingPathExtension("sqlite")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: databaseURL)
        try? FileManager.default.removeItem(at: URL(fileURLWithPath: databaseURL.path + "-wal"))
        try? FileManager.default.removeItem(at: URL(fileURLWithPath: databaseURL.path + "-shm"))
        databaseURL = nil
    }

    func testUsageSurvivesStoreReopenAndOpenSessionRecovery() throws {
        let connection = NetworkConnection(
            identifier: "en0:WiFi A",
            displayName: "WiFi A",
            interfaceName: "en0"
        )
        let firstDate = date("2024-03-13T10:00:00Z")
        let secondDate = date("2024-03-13T10:00:10Z")
        var engine = UsageAccountingEngine()

        do {
            let store = try UsageStore(databaseURL: databaseURL)
            let firstEvent = engine.process(NetworkSample(
                date: firstDate,
                connection: connection,
                counters: InterfaceCounters(receivedBytes: 1_000, sentBytes: 100)
            ))
            try store.record(
                event: firstEvent,
                observedAt: firstDate,
                bucketStart: UsageAggregator.bucketStart(for: firstDate, calendar: calendar)
            )

            let secondEvent = engine.process(NetworkSample(
                date: secondDate,
                connection: connection,
                counters: InterfaceCounters(receivedBytes: 1_250, sentBytes: 140)
            ))
            try store.record(
                event: secondEvent,
                observedAt: secondDate,
                bucketStart: UsageAggregator.bucketStart(for: secondDate, calendar: calendar)
            )

            let today = UsageAggregator.range(for: .today, now: secondDate, calendar: calendar)
            XCTAssertEqual(
                try store.summary(in: today),
                UsageSummary(downloadedBytes: 250, uploadedBytes: 40)
            )
        }

        let reopenedStore = try UsageStore(databaseURL: databaseURL)
        let today = UsageAggregator.range(for: .today, now: secondDate, calendar: calendar)
        XCTAssertEqual(
            try reopenedStore.summary(in: today),
            UsageSummary(downloadedBytes: 250, uploadedBytes: 40)
        )
        XCTAssertEqual(try reopenedStore.sessions().count, 1)
        XCTAssertEqual(try reopenedStore.closeOpenSessions(at: date("2024-03-13T10:01:00Z")), 0)
        XCTAssertEqual(try reopenedStore.sessions().first?.endedAt, date("2024-03-13T10:01:00Z"))
    }

    func testNetworkTotalsRemainSeparated() throws {
        let first = NetworkConnection(identifier: "en0:WiFi A", displayName: "WiFi A", interfaceName: "en0")
        let second = NetworkConnection(identifier: "en1:WiFi B", displayName: "WiFi B", interfaceName: "en1")
        let firstDate = date("2024-03-13T10:00:00Z")
        let secondDate = date("2024-03-13T11:00:00Z")
        var engine = UsageAccountingEngine()
        let store = try UsageStore(databaseURL: databaseURL)

        _ = try record(
            store: store,
            engine: &engine,
            sample: NetworkSample(
                date: firstDate,
                connection: first,
                counters: InterfaceCounters(receivedBytes: 10, sentBytes: 1)
            )
        )
        _ = try record(
            store: store,
            engine: &engine,
            sample: NetworkSample(
                date: date("2024-03-13T10:00:10Z"),
                connection: first,
                counters: InterfaceCounters(receivedBytes: 110, sentBytes: 11)
            )
        )
        _ = try record(
            store: store,
            engine: &engine,
            sample: NetworkSample(
                date: secondDate,
                connection: second,
                counters: InterfaceCounters(receivedBytes: 5, sentBytes: 2)
            )
        )
        _ = try record(
            store: store,
            engine: &engine,
            sample: NetworkSample(
                date: date("2024-03-13T11:00:10Z"),
                connection: second,
                counters: InterfaceCounters(receivedBytes: 45, sentBytes: 7)
            )
        )

        let today = UsageAggregator.range(for: .today, now: secondDate, calendar: calendar)
        let usages = try store.networkUsages(in: today)

        XCTAssertEqual(usages.map(\.connection.displayName), ["WiFi A", "WiFi B"])
        XCTAssertEqual(usages[0].summary, UsageSummary(downloadedBytes: 100, uploadedBytes: 10))
        XCTAssertEqual(usages[1].summary, UsageSummary(downloadedBytes: 40, uploadedBytes: 5))
        XCTAssertEqual(
            try store.summary(in: today),
            UsageSummary(downloadedBytes: 140, uploadedBytes: 15)
        )
    }

    func testHasUsageReportsWhetherAnyBucketsExist() throws {
        let connection = NetworkConnection(
            identifier: "wifi:ssid:Studio",
            displayName: "Studio",
            interfaceName: "en0"
        )
        let store = try UsageStore(databaseURL: databaseURL)
        XCTAssertFalse(try store.hasUsage())

        var engine = UsageAccountingEngine()
        let first = date("2024-03-13T10:00:00Z")
        let firstEvent = engine.process(NetworkSample(
            date: first,
            connection: connection,
            counters: InterfaceCounters(receivedBytes: 100, sentBytes: 10)
        ))
        let second = date("2024-03-13T10:00:10Z")
        let secondEvent = engine.process(NetworkSample(
            date: second,
            connection: connection,
            counters: InterfaceCounters(receivedBytes: 150, sentBytes: 15)
        ))
        try store.record(
            event: firstEvent,
            observedAt: first,
            bucketStart: UsageAggregator.bucketStart(for: first, calendar: calendar)
        )
        try store.record(
            event: secondEvent,
            observedAt: second,
            bucketStart: UsageAggregator.bucketStart(for: second, calendar: calendar)
        )

        XCTAssertTrue(try store.hasUsage())
    }

    func testUsageDoesNotCrossTheLocalMidnightBoundary() throws {
        var lagosCalendar = calendar
        lagosCalendar.timeZone = TimeZone(identifier: "Africa/Lagos")!
        let connection = NetworkConnection(
            identifier: "wifi:ssid:Studio",
            displayName: "Studio",
            interfaceName: "en0"
        )
        let beforeMidnight = date("2024-03-13T22:59:50Z")
        let afterMidnight = date("2024-03-13T23:00:10Z")
        var engine = UsageAccountingEngine()
        let store = try UsageStore(databaseURL: databaseURL)

        _ = try record(store: store, engine: &engine, sample: NetworkSample(
            date: beforeMidnight,
            connection: connection,
            counters: InterfaceCounters(receivedBytes: 1_000, sentBytes: 100)
        ), calendar: lagosCalendar)
        _ = try record(store: store, engine: &engine, sample: NetworkSample(
            date: afterMidnight,
            connection: connection,
            counters: InterfaceCounters(receivedBytes: 1_250, sentBytes: 140)
        ), calendar: lagosCalendar)

        XCTAssertEqual(
            try store.summary(in: UsageAggregator.range(for: .today, now: beforeMidnight, calendar: lagosCalendar)),
            UsageSummary(downloadedBytes: 0, uploadedBytes: 0)
        )
        XCTAssertEqual(
            try store.summary(in: UsageAggregator.range(for: .today, now: afterMidnight, calendar: lagosCalendar)),
            UsageSummary(downloadedBytes: 250, uploadedBytes: 40)
        )
    }

    func testResetTodayRemovesOnlyCurrentDayBucketsAndPreservesHistory() throws {
        let connection = NetworkConnection(
            identifier: "wifi:ssid:Studio",
            displayName: "Studio",
            interfaceName: "en0"
        )
        let yesterday = date("2024-03-12T10:00:00Z")
        let today = date("2024-03-13T10:00:00Z")
        var engine = UsageAccountingEngine()
        let store = try UsageStore(databaseURL: databaseURL)

        _ = try record(store: store, engine: &engine, sample: NetworkSample(
            date: yesterday,
            connection: connection,
            counters: InterfaceCounters(receivedBytes: 10, sentBytes: 1)
        ))
        _ = try record(store: store, engine: &engine, sample: NetworkSample(
            date: date("2024-03-12T10:00:10Z"),
            connection: connection,
            counters: InterfaceCounters(receivedBytes: 110, sentBytes: 11)
        ))
        _ = try record(store: store, engine: &engine, sample: NetworkSample(
            date: today,
            connection: connection,
            counters: InterfaceCounters(receivedBytes: 210, sentBytes: 21)
        ))
        _ = try record(store: store, engine: &engine, sample: NetworkSample(
            date: date("2024-03-13T10:00:10Z"),
            connection: connection,
            counters: InterfaceCounters(receivedBytes: 310, sentBytes: 31)
        ))

        let todayInterval = UsageAggregator.range(for: .today, now: today, calendar: calendar)
        let yesterdayInterval = UsageAggregator.range(for: .yesterday, now: today, calendar: calendar)
        try store.clearUsage(in: todayInterval)

        XCTAssertEqual(try store.summary(in: todayInterval), UsageSummary())
        XCTAssertEqual(
            try store.summary(in: yesterdayInterval),
            UsageSummary(downloadedBytes: 100, uploadedBytes: 10)
        )
        XCTAssertEqual(try store.sessions().count, 1)
    }

    @discardableResult
    private func record(
        store: UsageStore,
        engine: inout UsageAccountingEngine,
        sample: NetworkSample,
        calendar: Calendar? = nil
    ) throws -> AccountingEvent {
        let event = engine.process(sample)
        try store.record(
            event: event,
            observedAt: sample.date,
            bucketStart: UsageAggregator.bucketStart(for: sample.date, calendar: calendar ?? self.calendar)
        )
        return event
    }

    private func date(_ value: String) -> Date {
        ISO8601DateFormatter().date(from: value)!
    }
}
