import XCTest
@testable import Timeline

final class PlanningWeekMetricsTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return value
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testMultiDayEventIsCountedOnEveryDayItOverlaps() {
        let event = AgendaItem(title: "Konferens", start: date(2026, 12, 14, 13), end: date(2026, 12, 16, 11), category: .work)
        let days = PlanningWeekMetrics.days(in: [event], containing: date(2026, 12, 14), calendar: calendar)
        XCTAssertEqual(days.map(\.count), [1, 1, 1, 0, 0, 0, 0])
    }

    func testEventEndingAtMidnightDoesNotOccupyFollowingDay() {
        let event = AgendaItem(title: "Övernattning", start: date(2026, 12, 14, 20), end: date(2026, 12, 15), category: .personal)
        let days = PlanningWeekMetrics.days(in: [event], containing: date(2026, 12, 14), calendar: calendar)
        XCTAssertEqual(days.map(\.count), [1, 0, 0, 0, 0, 0, 0])
    }

    func testWeekEventsIncludeEventStartingBeforeWeekButOverlappingIt() {
        let event = AgendaItem(title: "Pågående", start: date(2026, 12, 13, 20), end: date(2026, 12, 14, 9), category: .work)
        let events = PlanningWeekMetrics.events(in: [event], containing: date(2026, 12, 14), calendar: calendar)
        XCTAssertEqual(events.map(\.title), ["Pågående"])
    }
}
