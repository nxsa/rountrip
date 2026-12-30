import Foundation
import XCTest
@testable import Roundtrip
@testable import RoundtripCore

final class HistoryManagementTests: XCTestCase {
    @MainActor
    func testReopeningDetailRetainsOriginForBack() async {
        let navigation = MainNavigation()
        for source in [DashboardSection.networks, .overview] {
            navigation.show(source)
            navigation.openDetail()
            navigation.openDetail()
            XCTAssertEqual(navigation.route, .detail)
            XCTAssertEqual(navigation.sidebarSelection, source)
            navigation.back()
            XCTAssertEqual(navigation.route, source)
        }
    }

    private let connection = NetworkConnection(
        identifier: "wifi:ssid:Test Network",
        displayName: "Test Network",
        interfaceName: "en0"
    )

    @MainActor
    func testClearHistoryStartsANewSessionWithoutRestoringDeletedUsage() async throws {
        let databaseURL = temporaryDatabaseURL()
        defer { try? FileManager.default.removeItem(at: databaseURL.deletingLastPathComponent()) }
        let store = try UsageStore(databaseURL: databaseURL)
        let now = Date()
        let calendar = Calendar.autoupdatingCurrent
        let yesterday = UsageAggregator.range(for: .yesterday, now: now, calendar: calendar)
        let previousSession = UsageSession(connection: connection, startedAt: yesterday.start)
        try store.record(
            event: AccountingEvent(delta: counters(down: 75, up: 25), activeSession: previousSession),
            observedAt: yesterday.start,
            bucketStart: yesterday.start
        )

        let provider = ManualSampleProvider()
        let state = AppState(sampleProvider: provider, store: store)
        state.selectPeriod(.yesterday)
        state.selectNetwork(connection)
        provider.send(connection, counters: counters(down: 100, up: 50), at: now)
        provider.send(connection, counters: counters(down: 200, up: 70), at: now)
        let activeSessionID = try XCTUnwrap(state.status.currentSession?.id)
        XCTAssertEqual(state.status.selectedSummary.totalBytes, 100)
        XCTAssertEqual(state.status.detailSummary.totalBytes, 120)
        XCTAssertEqual(state.status.detailSessionCount, 2)

        XCTAssertTrue(state.clearHistory())
        XCTAssertFalse(try store.hasUsage())
        XCTAssertTrue(try store.sessions().isEmpty)
        XCTAssertEqual(state.status.connection, connection)
        XCTAssertEqual(state.status.selectedPeriod, UsageSelection(preset: .yesterday))
        XCTAssertNil(state.status.selectedNetwork)
        XCTAssertNil(state.status.currentSession)
        XCTAssertFalse(state.status.hasStoredUsage)
        XCTAssertEqual(state.status.today.totalBytes, 0)
        XCTAssertEqual(state.status.selectedSummary.totalBytes, 0)
        XCTAssertEqual(state.status.detailSummary.totalBytes, 0)
        XCTAssertEqual(state.status.detailSessionCount, 0)
        XCTAssertTrue(state.status.networkList.isEmpty)
        XCTAssertFalse(state.status.todayChartPoints.contains { $0.summary.totalBytes > 0 })
        XCTAssertFalse(state.status.selectedChartPoints.contains { $0.summary.totalBytes > 0 })
        XCTAssertTrue(state.status.detailChartPoints.isEmpty)

        provider.send(connection, counters: counters(down: 250, up: 80), at: now.addingTimeInterval(1))
        XCTAssertFalse(try store.hasUsage())
        provider.send(connection, counters: counters(down: 300, up: 90), at: now.addingTimeInterval(2))

        let sessions = try store.sessions()
        XCTAssertEqual(sessions.count, 1)
        XCTAssertNotEqual(sessions.first?.id, activeSessionID)
        XCTAssertEqual(sessions.first?.totalBytes, 60)
        XCTAssertEqual(state.status.today.totalBytes, 60)
        XCTAssertEqual(try store.summary(in: yesterday).totalBytes, 0)
    }

    @MainActor
    func testFailedClearKeepsUsageAndCanBeRetried() async throws {
        let databaseURL = temporaryDatabaseURL()
        defer { try? FileManager.default.removeItem(at: databaseURL.deletingLastPathComponent()) }
        let store = try UsageStore(databaseURL: databaseURL)
        let provider = ManualSampleProvider()
        let state = AppState(sampleProvider: provider, store: store)
        let now = Date()
        provider.send(connection, counters: counters(down: 100, up: 50), at: now)
        provider.send(connection, counters: counters(down: 200, up: 80), at: now)
        state.selectNetwork(connection)
        let activeSessionID = try XCTUnwrap(state.status.currentSession?.id)
        let database = try SQLiteDatabase(url: databaseURL)
        try database.execute("""
        CREATE TRIGGER reject_clear BEFORE DELETE ON sessions
        BEGIN SELECT RAISE(ABORT, 'Session deletion failed'); END;
        """)

        XCTAssertFalse(state.clearHistory())
        XCTAssertTrue(try store.hasUsage())
        XCTAssertEqual(try store.sessions().first?.id, activeSessionID)
        XCTAssertEqual(state.status.today.totalBytes, 130)
        XCTAssertEqual(state.status.selectedNetwork, connection)
        XCTAssertEqual(state.status.currentSession?.id, activeSessionID)

        try database.execute("DROP TRIGGER reject_clear")
        XCTAssertTrue(state.clearHistory())
        XCTAssertFalse(try store.hasUsage())
        XCTAssertTrue(try store.sessions().isEmpty)
    }

    private func temporaryDatabaseURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("usage.sqlite")
    }

    private func counters(down: UInt64, up: UInt64) -> InterfaceCounters {
        InterfaceCounters(receivedBytes: down, sentBytes: up)
    }
}

@MainActor
private final class ManualSampleProvider: NetworkSampleProviding {
    var onSample: ((NetworkSample) -> Void)?
    let locationPermissionDenied = false

    func start() {}
    func stop() {}

    func send(_ connection: NetworkConnection, counters: InterfaceCounters, at date: Date) {
        onSample?(NetworkSample(date: date, connection: connection, counters: counters))
    }
}
