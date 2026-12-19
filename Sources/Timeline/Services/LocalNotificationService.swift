import Foundation
import UserNotifications
import Observation

@MainActor
@Observable
final class LocalNotificationService {
    private let center = UNUserNotificationCenter.current()
    // iOS supports a limited number of pending local notifications per app.
    // Keep headroom for other app features and system-managed requests.
    private static let maximumScheduledReminders = 30
    private static let maximumScheduledEvents = 30
    private var reminderOperation: Task<Void, Never>?
    private var eventOperation: Task<Void, Never>?
    private var reminderRequestRevision = 0
    private var eventRequestRevision = 0
    private var statusRequestRevision = 0
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    private(set) var isEnabled = UserDefaults.standard.bool(forKey: "timeline.reminderNotificationsEnabled")
    private(set) var eventNotificationsEnabled = UserDefaults.standard.bool(forKey: "timeline.eventNotificationsEnabled")
    private(set) var eventLeadTimeMinutes = UserDefaults.standard.object(forKey: "timeline.eventLeadTimeMinutes") as? Int ?? 15
    private(set) var lastError: String?
    private(set) var pendingCount = 0

    init() {
        refreshStatus()
    }

    var canSchedule: Bool {
        authorizationStatus == .authorized || authorizationStatus == .provisional
    }

    func refreshStatus() {
        statusRequestRevision &+= 1
        let revision = statusRequestRevision
        Task { @MainActor in
            let settings = await center.notificationSettings()
            guard revision == statusRequestRevision else { return }
            authorizationStatus = settings.authorizationStatus

            let requests = await center.pendingNotificationRequests()
            guard revision == statusRequestRevision else { return }
            pendingCount = requests.filter {
                $0.identifier.hasPrefix("timeline.reminder.") ||
                $0.identifier.hasPrefix("timeline.event.")
            }.count
        }
    }

    private func requestPermissionIfNeeded(isCurrent: @MainActor () -> Bool) async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            guard isCurrent() else { return false }

            let settings = await center.notificationSettings()
            guard isCurrent() else { return false }
            authorizationStatus = settings.authorizationStatus

            guard granted, canSchedule else {
                lastError = "Notiser är inte tillåtna. Aktivera dem för TIMELINE i iOS-inställningarna."
                return false
            }
            return true
        } catch {
            guard isCurrent() else { return false }
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func setEnabled(_ enabled: Bool, reminders: [ReminderItem]) async -> Bool {
        reminderRequestRevision &+= 1
        let revision = reminderRequestRevision
        lastError = nil
        if enabled {
            let settings = await center.notificationSettings()
            guard revision == reminderRequestRevision else { return false }
            authorizationStatus = settings.authorizationStatus
            if !canSchedule {
                guard await requestPermissionIfNeeded(isCurrent: { revision == self.reminderRequestRevision }), revision == reminderRequestRevision else { return false }
            }
        }
        guard revision == reminderRequestRevision else { return false }
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "timeline.reminderNotificationsEnabled")
        await enqueueReminderOperation {
            guard revision == self.reminderRequestRevision else { return }
            if enabled { await self.performReminderSchedule(reminders) }
            else { await self.removeAllNotifications(withPrefix: "timeline.reminder.") }
        }
        refreshStatus()
        return revision == reminderRequestRevision
    }

    @discardableResult
    func setEventNotificationsEnabled(_ enabled: Bool, events: [AgendaItem]) async -> Bool {
        eventRequestRevision &+= 1
        let revision = eventRequestRevision
        lastError = nil
        if enabled {
            let settings = await center.notificationSettings()
            guard revision == eventRequestRevision else { return false }
            authorizationStatus = settings.authorizationStatus
            if !canSchedule {
                guard await requestPermissionIfNeeded(isCurrent: { revision == self.eventRequestRevision }), revision == eventRequestRevision else { return false }
            }
        }
        guard revision == eventRequestRevision else { return false }
        eventNotificationsEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "timeline.eventNotificationsEnabled")
        await enqueueEventOperation {
            guard revision == self.eventRequestRevision else { return }
            if enabled { await self.performEventSchedule(events) }
            else { await self.removeAllNotifications(withPrefix: "timeline.event.") }
        }
        refreshStatus()
        return revision == eventRequestRevision
    }

    func setEventLeadTime(_ minutes: Int, events: [AgendaItem]) async {
        let allowed = [5, 15, 30, 60]
        guard allowed.contains(minutes) else { return }
        eventLeadTimeMinutes = minutes
        UserDefaults.standard.set(minutes, forKey: "timeline.eventLeadTimeMinutes")
        if eventNotificationsEnabled { await refreshScheduledEvents(events) }
    }

    func restorePreferences(remindersEnabled: Bool, eventsEnabled: Bool, leadTimeMinutes: Int) async {
        reminderRequestRevision &+= 1
        let reminderRevision = reminderRequestRevision
        eventRequestRevision &+= 1
        let eventRevision = eventRequestRevision
        isEnabled = remindersEnabled
        eventNotificationsEnabled = eventsEnabled
        eventLeadTimeMinutes = [5, 15, 30, 60].contains(leadTimeMinutes) ? leadTimeMinutes : 15
        UserDefaults.standard.set(remindersEnabled, forKey: "timeline.reminderNotificationsEnabled")
        UserDefaults.standard.set(eventsEnabled, forKey: "timeline.eventNotificationsEnabled")
        UserDefaults.standard.set(eventLeadTimeMinutes, forKey: "timeline.eventLeadTimeMinutes")

        if !remindersEnabled {
            await enqueueReminderOperation {
                guard reminderRevision == self.reminderRequestRevision else { return }
                await self.removeAllNotifications(withPrefix: "timeline.reminder.")
            }
        }
        if !eventsEnabled {
            await enqueueEventOperation {
                guard eventRevision == self.eventRequestRevision else { return }
                await self.removeAllNotifications(withPrefix: "timeline.event.")
            }
        }
        refreshStatus()
    }

    func cancelScheduledReminders() async {
        reminderRequestRevision &+= 1
        let revision = reminderRequestRevision
        await enqueueReminderOperation {
            guard revision == self.reminderRequestRevision else { return }
            await self.removeAllNotifications(withPrefix: "timeline.reminder.")
        }
        refreshStatus()
    }

    func cancelScheduledEvents() async {
        eventRequestRevision &+= 1
        let revision = eventRequestRevision
        await enqueueEventOperation {
            guard revision == self.eventRequestRevision else { return }
            await self.removeAllNotifications(withPrefix: "timeline.event.")
        }
        refreshStatus()
    }

    func refreshScheduledReminders(_ reminders: [ReminderItem]) async {
        guard isEnabled else { return }
        reminderRequestRevision &+= 1
        let revision = reminderRequestRevision
        authorizationStatus = await center.notificationSettings().authorizationStatus
        guard revision == reminderRequestRevision, isEnabled else { return }
        guard canSchedule else {
            lastError = "Notisbehörigheten är avstängd i iOS-inställningarna."
            await enqueueReminderOperation {
                guard revision == self.reminderRequestRevision else { return }
                await self.removeAllNotifications(withPrefix: "timeline.reminder.")
            }
            return
        }
        await enqueueReminderOperation {
            guard revision == self.reminderRequestRevision, self.isEnabled else { return }
            await self.performReminderSchedule(reminders)
        }
    }

    func refreshScheduledEvents(_ events: [AgendaItem]) async {
        guard eventNotificationsEnabled else { return }
        eventRequestRevision &+= 1
        let revision = eventRequestRevision
        authorizationStatus = await center.notificationSettings().authorizationStatus
        guard revision == eventRequestRevision, eventNotificationsEnabled else { return }
        guard canSchedule else {
            lastError = "Notisbehörigheten är avstängd i iOS-inställningarna."
            await enqueueEventOperation {
                guard revision == self.eventRequestRevision else { return }
                await self.removeAllNotifications(withPrefix: "timeline.event.")
            }
            return
        }
        await enqueueEventOperation {
            guard revision == self.eventRequestRevision, self.eventNotificationsEnabled else { return }
            await self.performEventSchedule(events)
        }
    }

    private func enqueueReminderOperation(_ operation: @escaping @MainActor () async -> Void) async {
        let previous = reminderOperation
        let next = Task { @MainActor in
            if let previous { await previous.value }
            await operation()
        }
        reminderOperation = next
        await next.value
    }

    private func enqueueEventOperation(_ operation: @escaping @MainActor () async -> Void) async {
        let previous = eventOperation
        let next = Task { @MainActor in
            if let previous { await previous.value }
            await operation()
        }
        eventOperation = next
        await next.value
    }

    private func performReminderSchedule(_ reminders: [ReminderItem]) async {
        await removeNotifications(withPrefix: "timeline.reminder.")
        let now = Date.now
        let upcoming = reminders
            .filter { !$0.isCompleted }
            .compactMap { item -> (ReminderItem, Date)? in
                guard let dueDate = item.dueDate else { return nil }
                guard let notificationDate = ReminderNotificationDate.resolve(
                    dueDate: dueDate,
                    hasTime: item.hasTime,
                    calendar: .current
                ) else { return nil }
                guard notificationDate > now else { return nil }
                return (item, notificationDate)
            }
            .sorted { $0.1 < $1.1 }
            .prefix(Self.maximumScheduledReminders)

        for (item, date) in upcoming {
            let content = UNMutableNotificationContent()
            content.title = "Påminnelse"
            content.body = item.title
            content.sound = .default
            content.userInfo = ["reminderIdentifier": item.id]
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date),
                repeats: false
            )
            do {
                try await center.add(UNNotificationRequest(
                    identifier: "timeline.reminder.\(item.id)",
                    content: content,
                    trigger: trigger
                ))
            } catch {
                lastError = error.localizedDescription
            }
        }
        refreshStatus()
    }

    private func performEventSchedule(_ events: [AgendaItem]) async {
        await removeNotifications(withPrefix: "timeline.event.")
        let now = Date.now
        let upcoming = events.compactMap { item -> (AgendaItem, Date)? in
            guard let notificationDate = EventNotificationDate.resolve(
                start: item.start,
                isAllDay: item.isAllDay,
                leadTimeMinutes: eventLeadTimeMinutes,
                calendar: .current
            ) else { return nil }
            guard notificationDate > now else { return nil }
            return (item, notificationDate)
        }
        .sorted { $0.1 < $1.1 }
        .prefix(Self.maximumScheduledEvents)

        for (item, date) in upcoming {
            let content = UNMutableNotificationContent()
            content.title = item.isAllDay ? "Heldagshändelse idag" : "Händelse snart"
            content.body = item.title
            content.sound = .default
            content.userInfo = ["eventIdentifier": item.id]
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date),
                repeats: false
            )
            do {
                try await center.add(UNNotificationRequest(
                    identifier: "timeline.event.\(item.id)",
                    content: content,
                    trigger: trigger
                ))
            } catch {
                lastError = error.localizedDescription
            }
        }
        refreshStatus()
    }

    private func removeNotifications(withPrefix prefix: String) async {
        let requests = await center.pendingNotificationRequests()
        let identifiers = requests.filter { $0.identifier.hasPrefix(prefix) }.map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    private func removeAllNotifications(withPrefix prefix: String) async {
        await removeNotifications(withPrefix: prefix)
        let delivered = await center.deliveredNotifications()
        let identifiers = delivered
            .map(\.request.identifier)
            .filter { $0.hasPrefix(prefix) }
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}
