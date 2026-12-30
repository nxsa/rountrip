import Foundation
import XCTest
import RoundtripCore
@testable import Roundtrip

final class UsagePlotTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 0)

    private func fixture(_ filter: TrafficFilter = .both, hour: Int = 10) -> UsagePlot {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let buckets = [
            UsageBucket(networkIdentifier: "a", startedAt: start),
            UsageBucket(networkIdentifier: "a", startedAt: start + 3600, downloadedBytes: 50, uploadedBytes: 5),
            UsageBucket(networkIdentifier: "a", startedAt: start + 7200, uploadedBytes: 40),
            UsageBucket(networkIdentifier: "a", startedAt: start + 57600, downloadedBytes: 1000)
        ]
        let points = UsageAggregator.hourlyChartPoints(
            from: buckets, in: DateInterval(start: start, duration: 86400), calendar: calendar
        )
        return UsagePlot(points: points, granularity: .hourly, filter: filter,
                         now: start + Double(hour * 3600), calendar: calendar)
    }

    func testFutureSlotsAreNeverNumericOrSelectable() {
        let plot = fixture()
        XCTAssertEqual(plot.points.count, 24)
        XCTAssertEqual(plot.currentIndex, 10)
        XCTAssertEqual(plot.reading(plot.points[16]), "Pending")
        XCTAssertNil(plot.date(at: 16.5 / 24))
        XCTAssertNil(plot.index(of: plot.points[16].date))
        XCTAssertEqual(plot.move(from: plot.points[10].date, by: 1), plot.points[10].date)
        XCTAssertEqual(plot.peak, 55)
        XCTAssertEqual(plot.date(at: 0), start)
        let past = fixture(hour: 24)
        XCTAssertNil(past.currentIndex)
        XCTAssertEqual(past.date(at: 1), past.points.last?.date)
    }

    func testUnknownCoverageDiffersFromMeasuredZero() {
        let plot = fixture()
        XCTAssertEqual(plot.reading(plot.points[0], compact: true), "Total 0 B")
        XCTAssertEqual(plot.reading(plot.points[3]), "No recorded usage")
        XCTAssertEqual(plot.date(at: 3.5 / 24), plot.points[3].date)
    }

    func testFilterChangesScaleAndReading() {
        let upload = fixture(.upload)
        XCTAssertEqual(upload.peak, 40)
        XCTAssertEqual(upload.busiest?.date, start + 7200)
        XCTAssertTrue(upload.reading(upload.points[1]).hasPrefix("Upload "))
        XCTAssertTrue(upload.summary.hasPrefix("Upload."))
        XCTAssertEqual(fixture(.download).peak, 50)
        XCTAssertEqual(fixture().points, upload.points)
    }

    func testHoverRestoresPinAndSecondActivationClears() {
        let plot = fixture()
        var cursor = PlotInspection()
        let pin = cursor.toggle(plot.date(at: 0), pin: nil)
        cursor.hover = plot.date(at: 1.5 / 24)
        XCTAssertEqual(cursor.active(pin: pin), plot.move(from: pin, by: 1))
        cursor.hover = nil
        XCTAssertEqual(cursor.active(pin: pin), start)
        XCTAssertEqual(fixture(hour: 11).index(of: pin), 0)
        XCTAssertNil(cursor.toggle(start, pin: pin))
        XCTAssertNil(cursor.active(pin: nil))
    }

    func testFallBackHoursHaveDistinctLabels() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let day = calendar.dateInterval(of: .day, for: ISO8601DateFormatter().date(from: "2024-11-03T18:00:00Z")!)!
        let points = UsageAggregator.hourlyChartPoints(from: [], in: day, calendar: calendar)
        let plot = UsagePlot(points: points, granularity: .hourly, filter: .both, now: day.end, calendar: calendar)
        XCTAssertEqual(points.count, 25)
        XCTAssertEqual(Set(points.map(plot.intervalLabel)).count, 25)
    }

    @MainActor
    func testAudioGraphOnlyIncludesMeasurementsAndFollowsFilter() async {
        let descriptor = UsageGraph(plot: fixture()).makeChartDescriptor()
        XCTAssertEqual(descriptor.series.first?.dataPoints.count, 3)
        UsageGraph(plot: fixture(.upload)).updateChartDescriptor(descriptor)
        XCTAssertEqual(descriptor.series.first?.name, "Upload")
        XCTAssertEqual(descriptor.summary, fixture(.upload).summary)
    }
}
