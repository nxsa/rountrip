import Foundation
import XCTest
@testable import Roundtrip
@testable import RoundtripCore

final class UsageAvailabilityTests: XCTestCase {
    private let wifi = NetworkConnection(identifier: "wifi:ssid:Studio", displayName: "Studio", interfaceName: "en0")

    @MainActor
    func testRecordedUsageSurvivesMissingWiFiNameAndDisconnect() async throws {
        let url = databaseURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let samples = AvailabilitySamples()
        let state = AppState(sampleProvider: samples, store: try UsageStore(databaseURL: url))
        let now = sampleDate()
        let unnamed = NetworkConnection(
            identifier: "wifi:interface:en0", displayName: "Wi-Fi", interfaceName: "en0", networkNameAvailable: false
        )
        samples.locationPermissionDenied = true
        samples.send(unnamed, bytes: 30, at: now)
        samples.send(unnamed, bytes: 130, at: now.addingTimeInterval(1))

        XCTAssertNotNil(state.status.networkNameWarning)
        XCTAssertTrue(state.status.todayUsageAvailable)
        XCTAssertEqual(state.status.today.totalBytes, 100)

        samples.send(nil, bytes: 0, at: now.addingTimeInterval(2))
        XCTAssertNil(state.status.connection)
        XCTAssertNil(state.status.networkNameWarning)
        XCTAssertTrue(state.status.todayUsageAvailable)
        XCTAssertEqual(state.status.today.totalBytes, 100)
        XCTAssertEqual(state.status.todayChartPoints.map(\.summary.totalBytes).reduce(0, +), 100)
    }

    @MainActor
    func testReadFailureKeepsAndMarksTheLastGoodSnapshot() async throws {
        let url = databaseURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let samples = AvailabilitySamples()
        let state = AppState(sampleProvider: samples, store: try UsageStore(databaseURL: url))
        let now = sampleDate()
        samples.send(wifi, bytes: 0, at: now)
        samples.send(wifi, bytes: 500, at: now.addingTimeInterval(1))
        let lastUpdated = state.status.storage.lastUpdated
        XCTAssertNotNil(lastUpdated)

        let database = try SQLiteDatabase(url: url)
        try database.execute("ALTER TABLE usage_buckets RENAME TO unavailable_buckets")
        state.refresh()
        XCTAssertEqual(state.status.storage, .stale(lastUpdated: lastUpdated))
        XCTAssertTrue(state.status.todayUsageAvailable)
        XCTAssertEqual(state.status.today.totalBytes, 500)
        XCTAssertEqual(state.status.selectedSummary.totalBytes, 500)

        state.selectPeriod(.yesterday)
        XCTAssertFalse(state.status.overviewUsageAvailable)
        XCTAssertEqual(state.status.selectedSummary.totalBytes, 0)
        XCTAssertEqual(state.status.today.totalBytes, 500)

        try database.execute("ALTER TABLE unavailable_buckets RENAME TO usage_buckets")
        state.refresh()
        XCTAssertFalse(state.status.storage.needsAttention)
        XCTAssertTrue(state.status.overviewUsageAvailable)
        XCTAssertEqual(state.status.selectedSummary.totalBytes, 0)
    }

    @MainActor
    func testClearDropsPendingUsageBeforeRetry() async throws {
        let url = databaseURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let samples = AvailabilitySamples()
        let store = try UsageStore(databaseURL: url)
        let state = AppState(sampleProvider: samples, store: store)
        let now = sampleDate()
        samples.send(wifi, bytes: 0, at: now)
        let database = try SQLiteDatabase(url: url)
        try database.execute("""
            CREATE TRIGGER reject_usage BEFORE INSERT ON usage_buckets
            BEGIN SELECT RAISE(ABORT, 'Usage write failed'); END;
            """)
        samples.send(wifi, bytes: 150, at: now.addingTimeInterval(1))
        XCTAssertTrue(state.status.storage.needsAttention)
        XCTAssertTrue(state.clearHistory())
        try database.execute("DROP TRIGGER reject_usage")
        state.refresh()
        XCTAssertNil(try store.storageInfo().earliestUsage)
        samples.send(wifi, bytes: 200, at: now.addingTimeInterval(2))
        samples.send(wifi, bytes: 220, at: now.addingTimeInterval(3))
        XCTAssertEqual(state.status.today.totalBytes, 20)
    }

    @MainActor
    func testRetrySavesPendingUsageOnce() async throws {
        let url = databaseURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let samples = AvailabilitySamples()
        let store = try UsageStore(databaseURL: url)
        let state = AppState(sampleProvider: samples, store: store)
        let now = sampleDate()
        samples.send(wifi, bytes: 0, at: now)
        samples.send(wifi, bytes: 100, at: now.addingTimeInterval(1))

        let database = try SQLiteDatabase(url: url)
        try database.execute("""
        CREATE TRIGGER reject_usage BEFORE INSERT ON usage_buckets
        BEGIN SELECT RAISE(ABORT, 'Usage write failed'); END;
        """)
        samples.send(wifi, bytes: 150, at: now.addingTimeInterval(2))
        samples.send(wifi, bytes: 270, at: now.addingTimeInterval(3))
        XCTAssertTrue(state.status.storage.needsAttention)
        XCTAssertEqual(state.status.today.totalBytes, 100)

        XCTAssertEqual(state.status.rate?.download, 120)
        XCTAssertEqual(MenuBarMode.download.display(for: state.status).text, "120 B/s")
        try database.execute("DROP TRIGGER reject_usage")
        state.refresh()
        state.refresh()
        XCTAssertFalse(state.status.storage.needsAttention)
        XCTAssertEqual(state.status.today.totalBytes, 270)
        XCTAssertEqual(state.status.rate?.download, 120)
        XCTAssertEqual(try store.sessions().first?.totalBytes, 270)
    }

    @MainActor
    func testUnavailableDatabaseShowsLiveOnlyWithHourlyUsage() async throws {
        let url = databaseURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let samples = AvailabilitySamples()
        let state = AppState(sampleProvider: samples, databaseURL: url)
        let now = sampleDate()
        samples.send(wifi, bytes: 10, at: now)
        samples.send(wifi, bytes: 260, at: now.addingTimeInterval(1))

        XCTAssertEqual(state.status.storage, .liveOnly)
        XCTAssertFalse(state.status.hasStoredUsage)
        XCTAssertTrue(state.status.overviewUsageAvailable)
        XCTAssertEqual(state.status.today.totalBytes, 250)
        XCTAssertEqual(state.status.todayChartPoints.map(\.summary.totalBytes).reduce(0, +), 250)

        state.selectPeriod(.yesterday)
        XCTAssertFalse(state.status.overviewUsageAvailable)
        XCTAssertEqual(state.status.today.totalBytes, 250)
        XCTAssertTrue(state.resetToday())
        XCTAssertEqual(state.status.rate?.download, 250)
        XCTAssertEqual(state.status.today.totalBytes, 0)
    }

    @MainActor
    func testDrillDownKeepsItsPeriodAndWiFiDetailsRequireTheCurrentNetwork() async throws {
        let url = databaseURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let samples = AvailabilitySamples()
        let state = AppState(sampleProvider: samples, store: try UsageStore(databaseURL: url))
        let now = sampleDate()
        let otherWiFi = NetworkConnection(identifier: "wifi:ssid:Home", displayName: "Home", interfaceName: "en0")

        samples.send(wifi, bytes: 0, at: now)
        samples.send(wifi, bytes: 80, at: now.addingTimeInterval(3_600))
        XCTAssertEqual(state.status.networkList.first?.lastSeen, now.addingTimeInterval(3_600))

        state.selectPeriod(.lastMonth)
        state.selectNetwork(otherWiFi, period: state.status.selectedPeriod)
        XCTAssertEqual(state.status.detailPeriod, UsageSelection(preset: .lastMonth))
        XCTAssertNil(state.status.selectedLiveWiFi)

        samples.send(otherWiFi, bytes: 90, at: now.addingTimeInterval(3_601))
        XCTAssertEqual(state.status.selectedLiveWiFi, otherWiFi)
        samples.send(nil, bytes: 0, at: now.addingTimeInterval(3_602))
        XCTAssertNil(state.status.selectedLiveWiFi)
        XCTAssertEqual(state.status.detailPeriod, UsageSelection(preset: .lastMonth))
    }

    func testMenuBarDistinguishesLoadingUnavailableZeroAndLiveUsage() {
        var status = NetworkStatus()
        XCTAssertEqual(status.menuBarUsage.text, "—")
        XCTAssertFalse(status.menuBarUsage.warning)
        status.storage = .stale(lastUpdated: nil)
        XCTAssertEqual(status.menuBarUsage.text, "—")
        XCTAssertTrue(status.menuBarUsage.warning)
        status.todayUsageAvailable = true
        status.storage = .saved(updatedAt: Date())
        XCTAssertEqual(status.menuBarUsage.text, "0 B")
        XCTAssertFalse(status.menuBarUsage.warning)
        status.storage = .liveOnly
        XCTAssertTrue(status.menuBarUsage.description.contains("live only"))
        XCTAssertTrue(status.menuBarUsage.warning)
    }

    @MainActor
    func testFailedRefreshAcrossMidnightHidesYesterdayUntilRecovery() async throws {
        let url = databaseURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let samples = AvailabilitySamples()
        let state = AppState(sampleProvider: samples, store: try UsageStore(databaseURL: url))
        state.selectNetwork(wifi)
        let midnight = Calendar.current.startOfDay(for: Date())
        samples.send(wifi, bytes: 0, at: midnight.addingTimeInterval(-10))
        samples.send(wifi, bytes: 500, at: midnight.addingTimeInterval(-5))
        let saved = state.status.menuBarUsage.text
        let database = try SQLiteDatabase(url: url)
        try database.execute("ALTER TABLE usage_buckets RENAME TO unavailable_buckets")
        samples.send(wifi, bytes: 520, at: midnight.addingTimeInterval(-1))
        XCTAssertEqual(state.status.menuBarUsage.text, saved)
        XCTAssertTrue(state.status.menuBarUsage.warning)
        samples.send(wifi, bytes: 540, at: midnight)
        XCTAssertEqual(state.status.menuBarUsage.text, "—")
        XCTAssertFalse(state.status.todayUsageAvailable)
        XCTAssertFalse(state.status.overviewUsageAvailable)
        XCTAssertFalse(state.status.detailUsageAvailable)
        try database.execute("ALTER TABLE unavailable_buckets RENAME TO usage_buckets")
        state.refresh()
        XCTAssertEqual(state.status.today.totalBytes, 20)
        XCTAssertFalse(state.status.menuBarUsage.warning)
        XCTAssertTrue(state.status.detailUsageAvailable)
        state.selectPeriod(.yesterday)
        XCTAssertEqual(state.status.selectedSummary.totalBytes, 520)
    }

    @MainActor
    func testHistoricalDrillDownKeepsParentIntervalAndTotals() async throws {
        let url = databaseURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let samples = AvailabilitySamples()
        let state = AppState(sampleProvider: samples, store: try UsageStore(databaseURL: url))
        let now = Date()
        let week = UsageSelection(.week).stepping(by: -5, now: now, calendar: .current)
        let interval = week.interval(at: now, calendar: .current)
        samples.send(wifi, bytes: 0, at: interval.start)
        samples.send(wifi, bytes: 120, at: interval.start.addingTimeInterval(10))
        samples.send(wifi, bytes: 150, at: interval.end)
        state.selectRange(week)
        XCTAssertEqual(state.status.selectedInterval, interval)
        XCTAssertEqual(state.status.selectedSummary.totalBytes, 120)
        XCTAssertEqual(state.status.networks.first?.summary.totalBytes, 120)
        state.selectNetwork(wifi, period: state.status.selectedPeriod)
        XCTAssertEqual(state.status.detailInterval, interval)
        XCTAssertEqual(state.status.detailChartPoints, state.status.selectedChartPoints)
        XCTAssertEqual(state.status.detailSummary.totalBytes, 120)
        state.selectDetailPeriod(.today)
        XCTAssertEqual(state.status.selectedInterval, interval)
        XCTAssertEqual(state.status.selectedSummary.totalBytes, 120)
    }

    func testMenuBarModesSeparateDailyAndLiveValues() {
        var status = NetworkStatus()
        XCTAssertEqual(MenuBarMode.download.display(for: status).text, "—")
        status.todayUsageAvailable = true
        status.storage = .saved(updatedAt: Date())
        status.today = UsageSummary(downloadedBytes: 1048576)
        status.rate = TransferRate(delta: InterfaceCounters(receivedBytes: 10240, sentBytes: 5120), elapsed: 5)
        XCTAssertEqual(MenuBarMode.dailyTotal.display(for: status).text, "1 MB")
        XCTAssertEqual(MenuBarMode.iconOnly.display(for: status).description, status.menuBarUsage.description)
        XCTAssertEqual(MenuBarMode.download.display(for: status).text, "2 KB/s")
        XCTAssertEqual(MenuBarMode.upload.display(for: status).text, "1 KB/s")
        XCTAssertEqual(MenuBarMode.combined.display(for: status).text, "3 KB/s")
        for mode in MenuBarMode.allCases {
            XCTAssertFalse(mode.display(for: status).description.isEmpty)
            XCTAssertEqual(MenuBarMode(rawValue: mode.rawValue), mode)
        }
        status.rate = TransferRate(delta: .zero, elapsed: 10)
        XCTAssertEqual(MenuBarMode.combined.display(for: status).text, "0 B/s")
    }

    @MainActor
    func testChangingIntervalWhileRunningUsesSampleDates() async throws {
        let url = databaseURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let samples = AvailabilitySamples()
        let state = AppState(sampleProvider: samples, store: try UsageStore(databaseURL: url))
        let now = sampleDate()
        samples.send(wifi, bytes: 100, at: now)
        for (interval, elapsed) in [(5.0, 5.0), (10.0, 15.0), (15.0, 30.0), (5.0, 37.5)] {
            state.updateSamplingInterval(interval)
            XCTAssertEqual(samples.interval, interval)
            samples.send(wifi, bytes: UInt64(elapsed * 10) + 100, at: now + elapsed)
            XCTAssertEqual(state.status.rate?.download, 10)
        }
        state.selectPeriod(.lastMonth)
        XCTAssertEqual(state.status.rate?.download, 10)
        XCTAssertTrue(state.resetToday())
        XCTAssertEqual(state.status.rate?.download, 10)
        XCTAssertTrue(state.clearHistory())
        XCTAssertNil(state.status.rate)
    }

    private func databaseURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("availability.sqlite")
    }

    private func sampleDate() -> Date {
        Calendar.autoupdatingCurrent.startOfDay(for: Date()).addingTimeInterval(300)
    }
}

@MainActor
private final class AvailabilitySamples: NetworkSampleProviding {
    var onSample: ((NetworkSample) -> Void)?
    var locationPermissionDenied = false

    var interval: TimeInterval?
    func updateSamplingInterval(_ interval: TimeInterval) { self.interval = interval }
    func start() {}
    func stop() {}

    func send(_ connection: NetworkConnection?, bytes: UInt64, at date: Date) {
        let counters = connection.map { _ in InterfaceCounters(receivedBytes: bytes, sentBytes: 0) }
        onSample?(NetworkSample(date: date, connection: connection, counters: counters))
    }
}
