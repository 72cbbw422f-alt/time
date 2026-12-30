import XCTest
@testable import Timeline

final class PlanningEventIntervalTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return value
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testMultiDayEventOverlapsEveryCalendarDayItOccupies() {
        let event = AgendaItem(
            title: "Konferens",
            start: date(2026, 12, 14, 13),
            end: date(2026, 12, 16, 11),
            category: .work
        )

        let overlaps = (14...17).map { day in
            PlanningEventInterval.overlaps(
                event,
                intervalStart: date(2026, 12, day),
                intervalEnd: date(2026, 12, day + 1),
                calendar: calendar
            )
        }

        XCTAssertEqual(overlaps, [true, true, true, false])
    }

    func testEventEndingAtMidnightDoesNotOverlapFollowingDay() {
        let event = AgendaItem(
            title: "Övernattning",
            start: date(2026, 12, 14, 20),
            end: date(2026, 12, 15),
            category: .personal
        )

        XCTAssertTrue(PlanningEventInterval.overlaps(
            event,
            intervalStart: date(2026, 12, 14),
            intervalEnd: date(2026, 12, 15),
            calendar: calendar
        ))
        XCTAssertFalse(PlanningEventInterval.overlaps(
            event,
            intervalStart: date(2026, 12, 15),
            intervalEnd: date(2026, 12, 16),
            calendar: calendar
        ))
    }

    func testEventStartingBeforeWeekIsIncludedWhenItContinuesIntoWeek() {
        let event = AgendaItem(
            title: "Pågående",
            start: date(2026, 12, 13, 20),
            end: date(2026, 12, 14, 9),
            category: .work
        )

        XCTAssertTrue(PlanningEventInterval.overlaps(
            event,
            intervalStart: date(2026, 12, 14),
            intervalEnd: date(2026, 12, 21),
            calendar: calendar
        ))
    }
}
