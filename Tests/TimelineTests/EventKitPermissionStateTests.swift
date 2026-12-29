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
}
