import EventKit
import Foundation
import Observation

enum ReminderAccessState: Equatable {
    case notDetermined
    case fullAccess
    case writeOnly
    case denied
    case restricted
    case unknown

    init(status: EKAuthorizationStatus) {
        switch status {
        case .notDetermined: self = .notDetermined
        case .fullAccess, .authorized: self = .fullAccess
        case .writeOnly: self = .writeOnly
        case .denied: self = .denied
        case .restricted: self = .restricted
        @unknown default: self = .unknown
        }
    }

    var canReadReminders: Bool { self == .fullAccess }
}

@MainActor
@Observable
final class ReminderAccessService {
    private let eventStore = EKEventStore()

    private(set) var accessState = ReminderAccessState(
        status: EKEventStore.authorizationStatus(for: .reminder)
    )
    private(set) var lastError: String?

    func refreshAuthorizationStatus() {
        accessState = ReminderAccessState(
            status: EKEventStore.authorizationStatus(for: .reminder)
        )
    }

    @discardableResult
    func requestFullAccess() async -> Bool {
        lastError = nil
        do {
            let granted = try await eventStore.requestFullAccessToReminders()
            refreshAuthorizationStatus()
            return granted
        } catch {
            lastError = error.localizedDescription
            refreshAuthorizationStatus()
            return false
        }
    }

    @discardableResult
    func completeReminder(withIdentifier identifier: String) -> Bool {
        guard accessState.canReadReminders else {
            lastError = "Full åtkomst till Påminnelser krävs för att slutföra en påminnelse."
            return false
        }
        guard let reminder = eventStore.calendarItem(withIdentifier: identifier) as? EKReminder else {
            lastError = "Påminnelsen kunde inte hittas. Uppdatera listan och försök igen."
            return false
        }
        reminder.isCompleted = true
        reminder.completionDate = .now
        do {
            try eventStore.save(reminder, commit: true)
            lastError = nil
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func fetchIncompleteReminders() async -> [ReminderItem] {
        refreshAuthorizationStatus()
        guard accessState.canReadReminders else { return [] }

        let predicate = eventStore.predicateForIncompleteReminders(
            withDueDateStarting: nil,
            ending: nil,
            calendars: nil
        )

        return await withCheckedContinuation { continuation in
            eventStore.fetchReminders(matching: predicate) { reminders in
                let items = (reminders ?? []).compactMap { reminder -> ReminderItem? in
                    guard let identifier = reminder.calendarItemIdentifier else { return nil }
                    let dueDate = reminder.dueDateComponents.flatMap { components in
                        Calendar.current.date(from: components)
                    }
                    return ReminderItem(
                        id: identifier,
                        title: reminder.title.isEmpty ? "Namnlös påminnelse" : reminder.title,
                        notes: reminder.notes,
                        dueDate: dueDate,
                        listTitle: reminder.calendar.title,
                        priority: reminder.priority,
                        isCompleted: reminder.isCompleted
                    )
                }.sorted {
                    switch ($0.dueDate, $1.dueDate) {
                    case let (left?, right?): return left < right
                    case (_?, nil): return true
                    case (nil, _?): return false
                    case (nil, nil): return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
                    }
                }
                continuation.resume(returning: items)
            }
        }
    }
}
