import XCTest
@testable import Timeline

final class NotificationSchedulePlannerTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return value
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func reminder(
        _ id: String,
        due: Date?,
        hasTime: Bool = true,
        completed: Bool = false
    ) -> ReminderItem {
        ReminderItem(
            id: id,
            title: id,
            notes: nil,
            dueDate: due,
            hasTime: hasTime,
            listTitle: "Test",
            listIdentifier: "test-list",
            priority: 0,
            isCompleted: completed
        )
    }

    func testReminderPlannerExcludesCompletedUndatedAndPastItems() {
        let now = date(2026, 12, 12, 12)
        let items = [
            reminder("completed", due: date(2026, 12, 13, 9), completed: true),
            reminder("undated", due: nil),
            reminder("past", due: date(2026, 12, 12, 11)),
            reminder("future", due: date(2026, 12, 13, 9))
        ]

        let result = NotificationSchedulePlanner.reminders(items, now: now, calendar: calendar)

        XCTAssertEqual(result.map(\.item.id), ["future"])
        XCTAssertEqual(result.first?.date, date(2026, 12, 13, 9))
    }

    func testReminderPlannerUsesNineForDateOnlyItems() {
        let now = date(2026, 12, 12, 8)
        let item = reminder("date-only", due: date(2026, 12, 12, 0), hasTime: false)

        let result = NotificationSchedulePlanner.reminders([item], now: now, calendar: calendar)

        XCTAssertEqual(result.map(\.date), [date(2026, 12, 12, 9)])
    }

    func testReminderPlannerSortsByFireDateAndAppliesLimit() {
        let now = date(2026, 12, 12, 8)
        let items = [
            reminder("third", due: date(2026, 12, 15, 9)),
            reminder("first", due: date(2026, 12, 13, 9)),
            reminder("second", due: date(2026, 12, 14, 9))
        ]

        let result = NotificationSchedulePlanner.reminders(items, now: now, calendar: calendar, limit: 2)

        XCTAssertEqual(result.map(\.item.id), ["first", "second"])
    }

    func testReminderPlannerReturnsEmptyForZeroOrNegativeLimit() {
        let now = date(2026, 12, 12, 8)
        let item = reminder("future", due: date(2026, 12, 13, 9))

        XCTAssertTrue(NotificationSchedulePlanner.reminders([item], now: now, calendar: calendar, limit: 0).isEmpty)
        XCTAssertTrue(NotificationSchedulePlanner.reminders([item], now: now, calendar: calendar, limit: -1).isEmpty)
    }

    func testEventPlannerExcludesPastNotificationDatesAndSorts() {
        let now = date(2026, 12, 12, 12)
        let items = [
            AgendaItem(title: "later", start: date(2026, 12, 13, 14), category: .work),
            AgendaItem(title: "past", start: date(2026, 12, 12, 12, 10), category: .work),
            AgendaItem(title: "earlier", start: date(2026, 12, 13, 10), category: .work)
        ]

        let result = NotificationSchedulePlanner.events(
            items,
            now: now,
            leadTimeMinutes: 15,
            calendar: calendar
        )

        XCTAssertEqual(result.map(\.item.title), ["earlier", "later"])
        XCTAssertEqual(result.map(\.date), [date(2026, 12, 13, 9, 45), date(2026, 12, 13, 13, 45)])
    }

    func testEventPlannerUsesNineForAllDayEvents() {
        let now = date(2026, 12, 12, 8)
        let item = AgendaItem(
            title: "heldag",
            start: date(2026, 12, 13, 0),
            category: .family,
            isAllDay: true
        )

        let result = NotificationSchedulePlanner.events([item], now: now, leadTimeMinutes: 60, calendar: calendar)

        XCTAssertEqual(result.map(\.date), [date(2026, 12, 13, 9)])
    }

    func testEventPlannerAppliesCapacityLimit() {
        let now = date(2026, 12, 12, 8)
        let items = (1...3).map { day in
            AgendaItem(title: "event-\(day)", start: date(2026, 12, 12 + day, 10), category: .work)
        }

        let result = NotificationSchedulePlanner.events(items, now: now, leadTimeMinutes: 15, calendar: calendar, limit: 2)

        XCTAssertEqual(result.map(\.item.title), ["event-1", "event-2"])
    }

    func testRollbackRemovesEveryTouchedIdentifierAndRestoresOnlyPreviousOnes() {
        let previous: Set<String> = [
            "timeline.reminder.existing",
            "timeline.reminder.also-existing",
            "timeline.reminder.obsolete"
        ]
        let touched: Set<String> = [
            "timeline.reminder.existing",
            "timeline.reminder.new"
        ]

        let result = NotificationScheduleTransaction.identifiersToRestore(
            previousIdentifiers: previous,
            touchedIdentifiers: touched
        )

        XCTAssertEqual(result.remove, touched)
        XCTAssertEqual(result.restore, ["timeline.reminder.existing"])
    }

    func testRollbackOfNewIdentifiersRemovesThemWithoutRestoringAnything() {
        let result = NotificationScheduleTransaction.identifiersToRestore(
            previousIdentifiers: ["timeline.event.old"],
            touchedIdentifiers: ["timeline.event.new"]
        )

        XCTAssertEqual(result.remove, ["timeline.event.new"])
        XCTAssertTrue(result.restore.isEmpty)
    }

    func testObsoleteIdentifierSelectionKeepsDesiredAndOtherFeatures() {
        let existing: Set<String> = [
            "timeline.event.keep",
            "timeline.event.remove",
            "timeline.reminder.keep",
            "other-feature.request"
        ]

        let result = NotificationScheduleTransaction.obsoleteIdentifiers(
            existingIdentifiers: existing,
            prefix: "timeline.event.",
            keeping: ["timeline.event.keep"]
        )

        XCTAssertEqual(result, ["timeline.event.remove"])
    }

    func testEmptyDesiredScheduleMarksAllExistingRequestsForPrefixAsObsolete() {
        let result = NotificationScheduleTransaction.obsoleteIdentifiers(
            existingIdentifiers: ["timeline.reminder.one", "timeline.reminder.two", "timeline.event.one"],
            prefix: "timeline.reminder.",
            keeping: []
        )

        XCTAssertEqual(result, ["timeline.reminder.one", "timeline.reminder.two"])
    }

}
