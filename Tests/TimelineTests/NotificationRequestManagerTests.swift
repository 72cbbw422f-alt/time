import XCTest
import UserNotifications
@testable import Timeline

@MainActor
private final class FakeNotificationRequestManager: NotificationRequestManaging {
    private(set) var requests: [String: UNNotificationRequest] = [:]
    var failingIdentifiers: Set<String> = []
    var failingAddCallNumbers: Set<Int> = []
    var onAdd: (() -> Void)?
    private(set) var addCallCount = 0

    init(requests: [UNNotificationRequest] = []) {
        self.requests = Dictionary(uniqueKeysWithValues: requests.map { ($0.identifier, $0) })
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        Array(requests.values)
    }

    func add(_ request: UNNotificationRequest) async throws {
        addCallCount += 1
        if failingIdentifiers.contains(request.identifier) || failingAddCallNumbers.contains(addCallCount) {
            throw TestFailure.addRejected
        }
        requests[request.identifier] = request
        onAdd?()
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        identifiers.forEach { requests.removeValue(forKey: $0) }
    }

    enum TestFailure: Error {
        case addRejected
    }

}

@MainActor
final class NotificationRequestManagerTests: XCTestCase {
    private func reminder(_ id: String, dueDate: Date) -> ReminderItem {
        ReminderItem(
            id: id,
            title: id,
            notes: nil,
            dueDate: dueDate,
            hasTime: true,
            listTitle: "Test",
            listIdentifier: "test-list",
            priority: 0,
            isCompleted: false
        )
    }

    private func request(_ identifier: String, body: String) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "Existing"
        content.body = body
        return UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
    }

    func testPartialAddFailureRestoresReplacedRequestAndRemovesNewRequest() async {
        let previous = request("timeline.reminder.first", body: "previous body")
        let manager = FakeNotificationRequestManager(requests: [previous])
        manager.failingIdentifiers = ["timeline.reminder.second"]
        let service = LocalNotificationService(requestManager: manager)
        let now = Date()
        let reminders = [
            reminder("first", dueDate: now.addingTimeInterval(86_400)),
            reminder("second", dueDate: now.addingTimeInterval(172_800))
        ]

        let succeeded = await service.performReminderSchedule(reminders, isCurrent: { true })

        XCTAssertFalse(succeeded)
        XCTAssertEqual(manager.requests["timeline.reminder.first"]?.content.body, "previous body")
        XCTAssertNil(manager.requests["timeline.reminder.second"])
    }

    func testRestoreFailureIsReportedAfterPartialScheduleFailure() async {
        let previous = request("timeline.reminder.first", body: "previous body")
        let manager = FakeNotificationRequestManager(requests: [previous])
        manager.failingAddCallNumbers = [2, 3]
        let service = LocalNotificationService(requestManager: manager)
        let now = Date()
        let reminders = [
            reminder("first", dueDate: now.addingTimeInterval(86_400)),
            reminder("second", dueDate: now.addingTimeInterval(172_800))
        ]

        let succeeded = await service.performReminderSchedule(reminders, isCurrent: { true })

        XCTAssertFalse(succeeded)
        XCTAssertNil(manager.requests["timeline.reminder.first"])
        XCTAssertTrue(service.lastError?.contains("Kunde inte återställa en tidigare notis") == true)
    }

    func testSupersededScheduleRollsBackRequestsAddedSoFar() async {
        let previous = request("timeline.reminder.first", body: "previous body")
        let manager = FakeNotificationRequestManager(requests: [previous])
        let service = LocalNotificationService(requestManager: manager)
        let now = Date()
        let reminders = [
            reminder("first", dueDate: now.addingTimeInterval(86_400)),
            reminder("second", dueDate: now.addingTimeInterval(172_800))
        ]
        var isCurrent = true
        manager.onAdd = { isCurrent = false }

        let succeeded = await service.performReminderSchedule(reminders, isCurrent: { isCurrent })

        XCTAssertFalse(succeeded)
        XCTAssertEqual(manager.requests["timeline.reminder.first"]?.content.body, "previous body")
        XCTAssertNil(manager.requests["timeline.reminder.second"])
    }

    func testEventPartialAddFailureRestoresPreviousEventRequest() async {
        let previous = request("timeline.event.first", body: "previous event")
        let manager = FakeNotificationRequestManager(requests: [previous])
        manager.failingIdentifiers = ["timeline.event.second"]
        let service = LocalNotificationService(requestManager: manager)
        let now = Date()
        let events = [
            AgendaItem(id: "first", title: "First", start: now.addingTimeInterval(86_400), category: .work),
            AgendaItem(id: "second", title: "Second", start: now.addingTimeInterval(172_800), category: .work)
        ]

        let succeeded = await service.performEventSchedule(events, isCurrent: { true })

        XCTAssertFalse(succeeded)
        XCTAssertEqual(manager.requests["timeline.event.first"]?.content.body, "previous event")
        XCTAssertNil(manager.requests["timeline.event.second"])
    }

    func testEventScheduleSupersededDuringAddRollsBack() async {
        let previous = request("timeline.event.first", body: "previous event")
        let manager = FakeNotificationRequestManager(requests: [previous])
        let service = LocalNotificationService(requestManager: manager)
        let now = Date()
        let events = [
            AgendaItem(id: "first", title: "First", start: now.addingTimeInterval(86_400), category: .work),
            AgendaItem(id: "second", title: "Second", start: now.addingTimeInterval(172_800), category: .work)
        ]
        var isCurrent = true
        manager.onAdd = { isCurrent = false }

        let succeeded = await service.performEventSchedule(events, isCurrent: { isCurrent })

        XCTAssertFalse(succeeded)
        XCTAssertEqual(manager.requests["timeline.event.first"]?.content.body, "previous event")
        XCTAssertNil(manager.requests["timeline.event.second"])
    }



    func testEventRestoreFailureIsReportedAfterPartialScheduleFailure() async {
        let previous = request("timeline.event.first", body: "previous event")
        let manager = FakeNotificationRequestManager(requests: [previous])
        manager.failingAddCallNumbers = [2, 3]
        let service = LocalNotificationService(requestManager: manager)
        let now = Date()
        let events = [
            AgendaItem(id: "first", title: "First", start: now.addingTimeInterval(86_400), category: .work),
            AgendaItem(id: "second", title: "Second", start: now.addingTimeInterval(172_800), category: .work)
        ]

        let succeeded = await service.performEventSchedule(events, isCurrent: { true })

        XCTAssertFalse(succeeded)
        XCTAssertNil(manager.requests["timeline.event.first"])
        XCTAssertTrue(service.lastError?.contains("Kunde inte återställa en tidigare notis") == true)
    }

    func testEmptyEventScheduleRemovesOnlyObsoleteEventRequests() async {
        let oldEvent = request("timeline.event.old", body: "old event")
        let reminderRequest = request("timeline.reminder.keep", body: "keep reminder")
        let manager = FakeNotificationRequestManager(requests: [oldEvent, reminderRequest])
        let service = LocalNotificationService(requestManager: manager)

        let succeeded = await service.performEventSchedule([], isCurrent: { true })

        XCTAssertTrue(succeeded)
        XCTAssertNil(manager.requests["timeline.event.old"])
        XCTAssertNotNil(manager.requests["timeline.reminder.keep"])
    }

}
