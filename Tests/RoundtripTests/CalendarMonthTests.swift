import Foundation
import XCTest
@testable import Roundtrip

final class CalendarMonthTests: XCTestCase {
    func testAprilGridRespectsFirstWeekday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = 1
        let april = try XCTUnwrap(calendar.date(from: DateComponents(year: 2025, month: 4, day: 21)))
        let month = CalendarMonth(containing: april, calendar: calendar)
        XCTAssertEqual(month.offset, 2)
        XCTAssertEqual(month.days.count, 30)
        XCTAssertEqual(month.weekdays.first, "Sun")
        calendar.firstWeekday = 2
        let monday = CalendarMonth(containing: april, calendar: calendar)
        XCTAssertEqual(monday.offset, 1)
        XCTAssertEqual(monday.weekdays.first, "Mon")
    }

    func testLeapDayAndSixWeekMonth() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        calendar.firstWeekday = 1
        let feb = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: 2, day: 1)))
        XCTAssertEqual(CalendarMonth(containing: feb, calendar: calendar).days.count, 29)
        let march = try XCTUnwrap(calendar.date(from: DateComponents(year: 2025, month: 3, day: 1)))
        let grid = CalendarMonth(containing: march, calendar: calendar)
        XCTAssertEqual(grid.offset, 6)
        XCTAssertEqual(grid.days.map { calendar.component(.day, from: $0) }, Array(1...31))
    }
}
