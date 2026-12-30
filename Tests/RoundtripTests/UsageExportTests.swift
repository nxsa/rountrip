import Foundation
import XCTest
@testable import RoundtripCore

final class UsageExportTests: XCTestCase {
    func testCalendarRangeIncludesLastDayAcrossClockChange() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let noon = try XCTUnwrap(calendar.date(from: DateComponents(year: 2025, month: 3, day: 9, hour: 12)))
        let interval = try XCTUnwrap(UsageExport.interval(from: noon, through: noon, calendar: calendar))
        XCTAssertEqual(interval.duration, 23 * 3600)
        XCTAssertNil(UsageExport.interval(from: interval.end, through: noon, calendar: calendar))
    }

    func testNetworkFieldsAreQuotedAndFormulaSafe() {
        XCTAssertEqual(UsageExport.networkField("A,\"B\"\nC"), "\"A,\"\"B\"\"\nC\"")
        for prefix in ["=", "+", "-", "@", "  =", "\t@", "\r+", "＝"] {
            XCTAssertEqual(UsageExport.networkField(prefix + "1"), "\"'" + prefix + "1\"")
        }
    }

    @MainActor
    func testExportAndStorageDetails() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("usage.sqlite")
        let destination = directory.appendingPathComponent("test.csv")
        let store = try UsageStore(databaseURL: url)
        XCTAssertNil(try store.storageInfo().earliestUsage)
        let database = try SQLiteDatabase(url: url)
        try database.execute("INSERT INTO networks VALUES ('x', '=1,2', 'en0', 0, 120), ('y', 'Home', 'en1', 0, 0)")
        try database.execute("""
            INSERT INTO usage_buckets VALUES ('a','x',0,0,10), ('b','x',60,12,34), ('c','x',120,56,78)
            """)
        let info = try store.storageInfo()
        XCTAssertEqual(info.earliestUsage, Date(timeIntervalSince1970: 0))
        XCTAssertEqual(info.networkCount, 2)
        XCTAssertGreaterThan(try XCTUnwrap(info.fileSize), 0)
        let interval = DateInterval(start: Date(timeIntervalSince1970: 60), duration: 60)
        try await UsageExport.write(databaseURL: url, interval: interval, destination: destination)
        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8),
                       "interval_start_utc,interval_end_utc,network,download_bytes,upload_bytes\r\n" +
                       "1970-01-01T00:01:00Z,1970-01-01T00:02:00Z,\"'=1,2\",12,34\r\n")
        try store.clearHistory()
        XCTAssertEqual(try store.storageInfo().networkCount, 0)
        XCTAssertNil(try store.storageInfo().earliestUsage)
    }

    @MainActor
    func testCancellationAndWriteFailure() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("usage.sqlite")
        let interval = DateInterval(start: Date(), duration: 60)
        try await UsageExport.write(databaseURL: url, interval: interval, destination: nil)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        let store = try UsageStore(databaseURL: url)
        for destination in [url, directory.appendingPathComponent("missing/file.csv")] {
            do {
                try await UsageExport.write(databaseURL: url, interval: interval, destination: destination)
                XCTFail("Expected write failure")
            } catch is CocoaError {}
        }
        XCTAssertEqual(try store.storageInfo().networkCount, 0)
    }
}
