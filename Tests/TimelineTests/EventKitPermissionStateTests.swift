import EventKit
import XCTest
@testable import Timeline

final class EventKitPermissionStateTests: XCTestCase {
    func testCalendarAccessRequiresFullReadPermission() {
        XCTAssertFalse(CalendarAccessState(status: .notDetermined).canReadEvents)
        XCTAssertTrue(CalendarAccessState(status: .fullAccess).canReadEvents)
        XCTAssertFalse(CalendarAccessState(status: .writeOnly).canReadEvents)
        XCTAssertFalse(CalendarAccessState(status: .denied).canReadEvents)
        XCTAssertFalse(CalendarAccessState(status: .restricted).canReadEvents)
    }

    func testReminderAccessRequiresFullReadPermission() {
        XCTAssertFalse(ReminderAccessState(status: .notDetermined).canReadReminders)
        XCTAssertTrue(ReminderAccessState(status: .fullAccess).canReadReminders)
        XCTAssertFalse(ReminderAccessState(status: .writeOnly).canReadReminders)
        XCTAssertFalse(ReminderAccessState(status: .denied).canReadReminders)
        XCTAssertFalse(ReminderAccessState(status: .restricted).canReadReminders)
    }

    func testCalendarAndReminderPermissionsAreIndependent() {
        let calendarDenied = CalendarAccessState(status: .denied)
        let remindersGranted = ReminderAccessState(status: .fullAccess)
        XCTAssertFalse(calendarDenied.canReadEvents)
        XCTAssertTrue(remindersGranted.canReadReminders)

        let calendarGranted = CalendarAccessState(status: .fullAccess)
        let remindersDenied = ReminderAccessState(status: .denied)
        XCTAssertTrue(calendarGranted.canReadEvents)
        XCTAssertFalse(remindersDenied.canReadReminders)
    }

    func testEveryUnavailableCalendarPermissionHasSpecificGuidance() {
        let states: [CalendarAccessState] = [
            .notDetermined, .writeOnly, .denied, .restricted, .unknown
        ]

        for state in states {
            XCTAssertFalse(
                state.userFacingMessage.isEmpty,
                "Expected guidance for calendar access state: \\(state)"
            )
        }

        XCTAssertTrue(CalendarAccessState.fullAccess.userFacingMessage.isEmpty)
        XCTAssertNotEqual(
            CalendarAccessState.writeOnly.userFacingMessage,
            CalendarAccessState.denied.userFacingMessage
        )
        XCTAssertTrue(
            CalendarAccessState.denied.userFacingMessage.contains("iOS-inställningarna")
        )
    }

    func testCalendarContentAvailabilityDistinguishesEmptyStates() {
        XCTAssertEqual(
            CalendarContentAvailability.resolve(canReadEvents: false, calendarCount: 0, visibleCalendarCount: 0),
            .accessUnavailable
        )
        XCTAssertEqual(
            CalendarContentAvailability.resolve(canReadEvents: true, calendarCount: 0, visibleCalendarCount: 0),
            .noCalendars
        )
        XCTAssertEqual(
            CalendarContentAvailability.resolve(canReadEvents: true, calendarCount: 4, visibleCalendarCount: 0),
            .allCalendarsHidden
        )
        XCTAssertEqual(
            CalendarContentAvailability.resolve(canReadEvents: true, calendarCount: 4, visibleCalendarCount: 2),
            .noEvents
        )
    }

    func testCalendarContentAvailabilityHasSpecificEmptyStateCopy() {
        let states: [CalendarContentAvailability] = [
            .accessUnavailable, .noCalendars, .allCalendarsHidden, .noEvents
        ]
        XCTAssertEqual(Set(states.map(\.emptyStateTitle)).count, states.count)
        XCTAssertTrue(states.allSatisfy { !$0.emptyStateMessage.isEmpty })
    }

}
