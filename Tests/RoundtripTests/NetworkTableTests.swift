import Foundation
import XCTest
import RoundtripCore
@testable import Roundtrip

final class NetworkTableTests: XCTestCase {
    private func row(_ id: String, down: UInt64, up: UInt64 = 0, visits: Int = 1) -> NetworkListRow {
        let connection = NetworkConnection(identifier: id, displayName: String(repeating: "Studio ", count: 20), interfaceName: "en0")
        let usage = NetworkUsage(connection: connection, summary: UsageSummary(downloadedBytes: down, uploadedBytes: up))
        return NetworkListRow(usage: usage, sessionCount: visits, lastSeen: Date(timeIntervalSince1970: Double(visits)))
    }

    func testRollingNetworkFiltersUseLocalCalendarDays() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2025, month: 3, day: 10, hour: 12)))
        let seven = NetworkDateFilter.lastSevenDays.interval(at: now, calendar: calendar)
        XCTAssertEqual(seven.duration, 167 * 3600)
        XCTAssertEqual(calendar.component(.day, from: seven.start), 4)
        XCTAssertEqual(calendar.component(.day, from: seven.end), 11)
        let previous = try XCTUnwrap(NetworkDateFilter.lastSevenDays.shiftedRange(by: -1, at: now, calendar: calendar))
        XCTAssertEqual(previous.interval(at: now, calendar: calendar).end, seven.start)
        XCTAssertEqual(previous.shiftedRange(by: 1, at: now, calendar: calendar), .custom(seven))
        XCTAssertNil(NetworkDateFilter.allTime.shiftedRange(by: -1, at: now, calendar: calendar))
        let years = NetworkDateFilter.lastThreeYears.interval(at: now, calendar: calendar)
        XCTAssertEqual(calendar.component(.year, from: years.start), 2022)
        XCTAssertEqual(years.end, seven.end)
        XCTAssertEqual(NetworkDateFilter.lastSevenDays.interval(at: seven.end, calendar: calendar).end,
                       seven.end.addingTimeInterval(86400))
    }

    func testRawSortKeysAndDuplicateNames() {
        let rows = [row("b", down: 900_000_000, up: 15, visits: 10), row("a", down: 2_000_000_000, up: 5, visits: 2)]
        for column in NetworkSort.allCases {
            for direction in ["asc", "desc"] {
                let key = column.rawValue + "." + direction
                let order = NetworkSort.restore(key)
                XCTAssertEqual(NetworkSort.preference(order[0]), key)
                let sorted = NetworkListRow.displayed(rows, search: "studio", sort: order)
                let ascending = [.total, .download].contains(column) ? "b" : "a"
                let expected = direction == "asc" || column == .name ? ascending : (ascending == "a" ? "b" : "a")
                XCTAssertEqual(sorted.first?.id, expected, key)
            }
        }
        XCTAssertEqual(NetworkListRow.displayed(rows, search: "", sort: NetworkSort.restore("invalid")).first?.id, "a")
    }

    func testThousandNetworksAndSelectionAfterRankingChange() {
        var rows = (0..<1000).map { row("wifi:\($0)", down: UInt64($0)) }
        let sort = NetworkSort.restore("total.desc")
        let results = NetworkListRow.displayed(rows, search: "Wi-Fi", sort: sort)
        XCTAssertEqual(results.count, 1000)
        let selectedID = results.last?.id
        rows[0] = row("wifi:0", down: 10000)
        XCTAssertEqual(NetworkListRow.displayed(rows, search: "en0", sort: sort).first?.id, selectedID)
        XCTAssertTrue(NetworkListRow.displayed(rows, search: "no matches", sort: sort).isEmpty)
    }

    func testSessionBoundariesAndBucketTotals() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try UsageStore(databaseURL: directory.appendingPathComponent("test.sqlite"))
        let connection = row("a", down: 0).usage.connection
        let start = Date(timeIntervalSince1970: 86400)
        let range = DateInterval(start: start, duration: 3600)
        for (from, to) in [(-120, 0), (-60, 120), (120, 3600), (3600, 3700)] {
            let session = UsageSession(connection: connection, startedAt: start + Double(from), endedAt: start + Double(to))
            try store.record(event: AccountingEvent(delta: InterfaceCounters(receivedBytes: 25, sentBytes: 5),
                                                    activeSession: session),
                             observedAt: start + Double(to), bucketStart: start + Double(from))
        }
        let result = try XCTUnwrap(store.networkHistory(in: range).first)
        XCTAssertEqual(result.sessions, 2)
        XCTAssertEqual(result.usage.summary.totalBytes, 30)
        XCTAssertEqual(result.lastSeen, start + 3700)
        XCTAssertTrue(try store.sessions(networkIdentifier: "other").isEmpty)
    }

    @MainActor
    func testAllTimeAndScopedDetailFollowTableAfterSampleAndBack() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try UsageStore(databaseURL: directory.appendingPathComponent("test.sqlite"))
        let connection = row("a", down: 0).usage.connection
        let now = Date()
        let previous = UsageAggregator.range(for: .yesterday, now: now)
        let session = UsageSession(connection: connection, startedAt: previous.start, endedAt: previous.start + 300)
        try store.record(event: AccountingEvent(delta: InterfaceCounters(receivedBytes: 40, sentBytes: 5), activeSession: session),
                         observedAt: previous.start + 300, bucketStart: previous.start)
        let provider = TableSamples()
        let state = AppState(sampleProvider: provider, store: store)
        let navigation = MainNavigation()
        navigation.show(.networks)
        provider.send(connection, at: now, bytes: 100)
        provider.send(connection, at: now, bytes: 200)
        XCTAssertEqual(state.status.networkFilter, .today)
        state.selectNetwork(connection, filter: state.status.networkFilter)
        XCTAssertFalse(state.status.detailAllTime)
        XCTAssertEqual(state.status.detailSummary.totalBytes, 100)
        XCTAssertEqual(state.status.networkList.first?.total, 100)
        state.selectNetwork(connection, period: nil)
        XCTAssertTrue(state.status.detailAllTime)
        XCTAssertEqual(state.status.detailSummary.totalBytes, 145)
        XCTAssertEqual(state.status.networkList.first?.total, 100)
        XCTAssertEqual(state.status.detailChartPoints.reduce(0) { $0 + $1.summary.totalBytes }, 100)
        state.selectNetworkRange(UsageSelection(preset: .yesterday, now: now))
        let selected = try XCTUnwrap(state.status.networkList.first)
        state.selectNetwork(selected.usage.connection, filter: state.status.networkFilter)
        navigation.openDetail()
        provider.send(connection, at: now, bytes: 900)
        navigation.back()
        XCTAssertEqual(navigation.route, .networks)
        XCTAssertFalse(state.status.detailAllTime)
        XCTAssertEqual(state.status.networkInterval, previous)
        XCTAssertEqual(state.status.detailInterval, previous)
        XCTAssertEqual(state.status.detailSessionCount, 1)
        XCTAssertEqual(state.status.detailSummary.totalBytes, 45)
        XCTAssertEqual(state.status.networkList.first?.sessionCount, 1)
        XCTAssertEqual(state.status.networkList.first?.id, selected.id)
        XCTAssertEqual(state.status.networkList.first?.total, 45)

        let custom = try XCTUnwrap(UsageExport.interval(from: previous.start, through: now))
        for filter in [NetworkDateFilter.custom(custom), .lastSevenDays, .lastThreeYears, .allTime] {
            state.applyNetworkFilter(filter)
            state.selectNetwork(connection, filter: state.status.networkFilter)
            XCTAssertEqual(state.status.networkInterval, state.status.detailInterval)
            XCTAssertEqual(state.status.networkList.first?.total, 845)
            XCTAssertEqual(state.status.detailSummary.totalBytes, 845)
            XCTAssertEqual(state.status.detailSessionCount, 2)
            XCTAssertEqual(state.status.detailChartDay != nil, filter == .lastThreeYears)
        }
        state.applyNetworkFilter(.custom(previous))
        XCTAssertEqual(state.status.networkList.first?.total, 45)
    }
}

@MainActor
private final class TableSamples: NetworkSampleProviding {
    var onSample: ((NetworkSample) -> Void)?
    let locationPermissionDenied = false
    func start() {}
    func stop() {}
    func send(_ connection: NetworkConnection, at date: Date, bytes: UInt64) {
        onSample?(NetworkSample(date: date, connection: connection,
                                counters: InterfaceCounters(receivedBytes: bytes, sentBytes: 0)))
    }
}
