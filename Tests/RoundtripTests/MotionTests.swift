import Foundation
import XCTest
@testable import Roundtrip
import RoundtripCore

final class MotionTests: XCTestCase {
    private var calendar: Calendar {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = TimeZone(identifier: "America/New_York")!
        return local
    }

    func testRepeatedSelectionDoesNotRestartMotion() {
        let now = Date(timeIntervalSince1970: 1_740_000_000)
        let yesterday = UsageSelection(preset: .yesterday, now: now, calendar: calendar)
        var change = DateChange()
        XCTAssertEqual(change.revision, 0)
        change.select(from: .today, to: yesterday, now: now, calendar: calendar)
        XCTAssertFalse(change.crossfade)
        change.select(from: yesterday, to: yesterday, now: now + 10, calendar: calendar)
        XCTAssertEqual(change.revision, 1)
    }

    func testChangesBetweenDifferentTimeAxesCrossfade() {
        let now = ISO8601DateFormatter().date(from: "2024-03-10T15:00:00Z")!
        let yesterday = UsageSelection(preset: .yesterday, now: now, calendar: calendar)
        let february = UsageSelection(preset: .lastMonth, now: now, calendar: calendar)
        var change = DateChange()
        change.select(from: yesterday, to: .today, now: now, calendar: calendar)
        XCTAssertTrue(change.crossfade)
        change.select(from: .today, to: UsageSelection(.week), now: now, calendar: calendar)
        XCTAssertTrue(change.crossfade)
        change.select(from: UsageSelection(.month), to: february, now: now, calendar: calendar)
        XCTAssertTrue(change.crossfade)
        change.select(from: UsageSelection(.week), to: UsageSelection(preset: .lastWeek, now: now, calendar: calendar),
                      now: now, calendar: calendar)
        XCTAssertFalse(change.crossfade)
        XCTAssertEqual(change.revision, 4)
    }

    @MainActor
    func testRapidRoutingKeepsLatestDestinationAndResetsAnimationIntent() async {
        let navigation = MainNavigation()
        navigation.show(.networks)
        navigation.openDetail(animated: true)
        XCTAssertTrue(navigation.animatesDetailChange)
        navigation.back(animated: true)
        XCTAssertEqual(navigation.route, .networks)
        XCTAssertTrue(navigation.animatesDetailChange)
        navigation.openDetail()
        XCTAssertFalse(navigation.animatesDetailChange)
        navigation.back()
        XCTAssertFalse(navigation.animatesDetailChange)
        navigation.openDetail(animated: true)
        navigation.show(.overview)
        await Task.yield()
        XCTAssertEqual(navigation.route, .overview)
        XCTAssertEqual(navigation.sidebarSelection, .overview)
        XCTAssertFalse(navigation.animatesDetailChange)
    }
}
