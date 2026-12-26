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

    func availableReminderLists() -> [EKCalendar] {
        guard accessState.canReadReminders else { return [] }
        return eventStore.calendars(for: .reminder)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    @discardableResult
    func createReminder(title: String, notes: String?, dueDate: Date?, hasTime: Bool, priority: Int, preferredListIdentifier: String? = nil) -> Bool {
        guard accessState.canReadReminders else {
            lastError = "Full åtkomst till Påminnelser krävs för att skapa påminnelser."
            return false
        }
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            lastError = "Ange en titel för påminnelsen."
            return false
        }
        let availableLists = eventStore.calendars(for: .reminder)
        let resolution = ReminderListSelectionResolution.resolve(
            selectedIdentifier: preferredListIdentifier,
            availableIdentifiers: Set(availableLists.map(\.calendarIdentifier)),
            defaultIdentifier: eventStore.defaultCalendarForNewReminders()?.calendarIdentifier
        )
        let targetIdentifier: String
        switch resolution {
        case .selected(let identifier), .systemDefault(let identifier):
            targetIdentifier = identifier
        case .selectedListUnavailable:
            lastError = "Den valda påminnelselistan är inte längre tillgänglig. Välj lista igen innan du sparar."
            return false
        case .systemDefaultUnavailable:
            lastError = "Det finns ingen tillgänglig standardlista för nya påminnelser."
            return false
        }
        guard let targetList = availableLists.first(where: {
            $0.calendarIdentifier == targetIdentifier
        }) else {
            lastError = "Den valda påminnelselistan är inte längre tillgänglig. Välj lista igen innan du sparar."
            return false
        }
        guard targetList.allowsContentModifications else {
            lastError = "Den valda påminnelselistan är skrivskyddad. Välj en lista där du får skapa påminnelser."
            return false
        }

        let reminder = EKReminder(eventStore: eventStore)
        reminder.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        reminder.notes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        reminder.calendar = targetList
        reminder.priority = min(max(priority, 0), 9)
        if let dueDate {
            reminder.dueDateComponents = ReminderDueDateComponents.make(
                from: dueDate,
                hasTime: hasTime,
                calendar: .current
            )
        }

        do {
            try eventStore.save(reminder, commit: true)
            lastError = nil
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func updateReminder(_ item: ReminderItem, title: String, notes: String?, dueDate: Date?, hasTime: Bool, priority: Int) -> Bool {
        guard accessState.canReadReminders else {
            lastError = "Full åtkomst till Påminnelser krävs för att ändra påminnelser."
            return false
        }
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            lastError = "Ange en titel för påminnelsen."
            return false
        }
        guard let reminder = eventStore.calendarItem(withIdentifier: item.id) as? EKReminder else {
            lastError = "Påminnelsen kunde inte hittas. Uppdatera listan och försök igen."
            return false
        }

        guard matchesSnapshot(reminder, item: item) else {
            lastError = "Påminnelsen har ändrats i Apple Påminnelser sedan den öppnades. Dina ändringar sparades inte. Stäng och öppna påminnelsen igen för att hämta den senaste versionen."
            return false
        }
        guard reminder.calendar.allowsContentModifications else {
            lastError = "Påminnelsen ligger i en skrivskyddad lista och kan inte ändras här."
            return false
        }

        reminder.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        reminder.notes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        reminder.priority = min(max(priority, 0), 9)
        if let dueDate {
            reminder.dueDateComponents = ReminderDueDateComponents.make(
                from: dueDate,
                hasTime: hasTime,
                calendar: .current
            )
        } else {
            reminder.dueDateComponents = nil
        }

        do {
            try eventStore.save(reminder, commit: true)
            lastError = nil
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    private func matchesSnapshot(_ reminder: EKReminder, item: ReminderItem) -> Bool {
        let liveTitle = reminder.title.isEmpty ? "Namnlös påminnelse" : reminder.title
        guard
            liveTitle == item.title,
            reminder.notes == item.notes,
            reminder.priority == item.priority,
            reminder.isCompleted == item.isCompleted,
            reminder.calendar.calendarIdentifier == item.listIdentifier
        else {
            return false
        }

        let liveComponents = reminder.dueDateComponents
        let liveHasTime = liveComponents?.hour != nil || liveComponents?.minute != nil
        guard liveHasTime == item.hasTime else { return false }
        let liveDueDate = liveComponents.flatMap { Calendar.current.date(from: $0) }
        return normalizedMinuteComponents(liveDueDate, hasTime: liveHasTime) == normalizedMinuteComponents(item.dueDate, hasTime: item.hasTime)
    }

    private func normalizedMinuteComponents(_ date: Date?, hasTime: Bool) -> DateComponents? {
        date.map {
            Calendar.current.dateComponents(
                hasTime ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day],
                from: $0
            )
        }
    }

    @discardableResult
    func deleteReminder(_ item: ReminderItem) -> Bool {
        guard accessState.canReadReminders else {
            lastError = "Full åtkomst till Påminnelser krävs för att ta bort påminnelser."
            return false
        }
        guard let reminder = eventStore.calendarItem(withIdentifier: item.id) as? EKReminder else {
            lastError = "Påminnelsen kunde inte hittas. Uppdatera listan och försök igen."
            return false
        }
        guard matchesSnapshot(reminder, item: item) else {
            lastError = "Påminnelsen har ändrats i Apple Påminnelser sedan listan hämtades. Den togs inte bort. Uppdatera listan och försök igen."
            return false
        }
        guard reminder.calendar.allowsContentModifications else {
            lastError = "Påminnelsen ligger i en skrivskyddad lista och kan inte tas bort här."
            return false
        }
        do {
            try eventStore.remove(reminder, commit: true)
            lastError = nil
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func completeReminder(_ item: ReminderItem) -> Bool {
        guard accessState.canReadReminders else {
            lastError = "Full åtkomst till Påminnelser krävs för att slutföra en påminnelse."
            return false
        }
        guard let reminder = eventStore.calendarItem(withIdentifier: item.id) as? EKReminder else {
            lastError = "Påminnelsen kunde inte hittas. Uppdatera listan och försök igen."
            return false
        }
        guard matchesSnapshot(reminder, item: item) else {
            lastError = "Påminnelsen har ändrats i Apple Påminnelser sedan listan hämtades. Den markerades inte som klar. Uppdatera listan och försök igen."
            return false
        }
        guard reminder.calendar.allowsContentModifications else {
            lastError = "Påminnelsen ligger i en skrivskyddad lista och kan inte markeras som klar här."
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

    func fetchIncompleteReminders() async -> [ReminderItem]? {
        // Clear a previous CRUD error before a fresh read. Otherwise the
        // Reminders and Tasks screens can keep showing a stale error after
        // the next successful fetch.
        lastError = nil
        refreshAuthorizationStatus()
        guard accessState.canReadReminders else {
            lastError = "Full läsbehörighet till Apple Påminnelser krävs för att hämta listan."
            return nil
        }

        let predicate = eventStore.predicateForIncompleteReminders(
            withDueDateStarting: nil,
            ending: nil,
            calendars: nil
        )

        return await withCheckedContinuation { continuation in
            eventStore.fetchReminders(matching: predicate) { reminders in
                guard let reminders else {
                    self.lastError = "Påminnelser kunde inte hämtas från Apple Påminnelser. Dina befintliga notiser lämnas oförändrade."
                    continuation.resume(returning: nil)
                    return
                }
                let items = reminders.compactMap { reminder -> ReminderItem? in
                    let identifier = reminder.calendarItemIdentifier
                    let dueComponents = reminder.dueDateComponents
                    let dueDate = dueComponents.flatMap { components in
                        Calendar.current.date(from: components)
                    }
                    let hasTime = dueComponents?.hour != nil || dueComponents?.minute != nil
                    return ReminderItem(
                        id: identifier,
                        title: reminder.title.isEmpty ? "Namnlös påminnelse" : reminder.title,
                        notes: reminder.notes,
                        dueDate: dueDate,
                        hasTime: hasTime,
                        listTitle: reminder.calendar.title,
                        listIdentifier: reminder.calendar.calendarIdentifier,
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
