import Foundation
import UserNotifications
import Observation

@MainActor
@Observable
final class LocalNotificationService {
    private let center = UNUserNotificationCenter.current()
    private var reminderOperation: Task<Void, Never>?
    private var eventOperation: Task<Void, Never>?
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
        center.getNotificationSettings { [weak self] settings in
            Task { @MainActor in
                self?.authorizationStatus = settings.authorizationStatus
                self?.center.getPendingNotificationRequests { requests in
                    Task { @MainActor in
                        self?.pendingCount = requests.filter {
                            $0.identifier.hasPrefix("timeline.reminder.") ||
                            $0.identifier.hasPrefix("timeline.event.")
                        }.count
                    }
                }
            }
        }
    }

    private func requestPermissionIfNeeded() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            authorizationStatus = await center.notificationSettings().authorizationStatus
            guard granted else {
                lastError = "Notiser är inte tillåtna. Aktivera dem för TIMELINE i iOS-inställningarna."
                return false
            }
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func setEnabled(_ enabled: Bool, reminders: [ReminderItem]) async -> Bool {
        lastError = nil
        if enabled && !canSchedule {
            guard await requestPermissionIfNeeded() else { return false }
        }
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "timeline.reminderNotificationsEnabled")
        if enabled { await enqueueReminderOperation { await self.performReminderSchedule(reminders) } }
        else { await enqueueReminderOperation { await self.removeNotifications(withPrefix: "timeline.reminder.") } }
        refreshStatus()
        return true
    }

    @discardableResult
    func setEventNotificationsEnabled(_ enabled: Bool, events: [AgendaItem]) async -> Bool {
        lastError = nil
        if enabled && !canSchedule {
            guard await requestPermissionIfNeeded() else { return false }
        }
        eventNotificationsEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "timeline.eventNotificationsEnabled")
        if enabled { await enqueueEventOperation { await self.performEventSchedule(events) } }
        else { await enqueueEventOperation { await self.removeNotifications(withPrefix: "timeline.event.") } }
        refreshStatus()
        return true
    }

    func setEventLeadTime(_ minutes: Int, events: [AgendaItem]) async {
        let allowed = [5, 15, 30, 60]
        guard allowed.contains(minutes) else { return }
        eventLeadTimeMinutes = minutes
        UserDefaults.standard.set(minutes, forKey: "timeline.eventLeadTimeMinutes")
        if eventNotificationsEnabled { await refreshScheduledEvents(events) }
    }

    func restorePreferences(remindersEnabled: Bool, eventsEnabled: Bool, leadTimeMinutes: Int) async {
        isEnabled = remindersEnabled
        eventNotificationsEnabled = eventsEnabled
        eventLeadTimeMinutes = [5, 15, 30, 60].contains(leadTimeMinutes) ? leadTimeMinutes : 15
        UserDefaults.standard.set(remindersEnabled, forKey: "timeline.reminderNotificationsEnabled")
        UserDefaults.standard.set(eventsEnabled, forKey: "timeline.eventNotificationsEnabled")
        UserDefaults.standard.set(eventLeadTimeMinutes, forKey: "timeline.eventLeadTimeMinutes")

        if !remindersEnabled { await cancelScheduledReminders() }
        if !eventsEnabled { await cancelScheduledEvents() }
        refreshStatus()
    }

    func cancelScheduledReminders() async {
        await enqueueReminderOperation { await self.removeNotifications(withPrefix: "timeline.reminder.") }
        refreshStatus()
    }

    func cancelScheduledEvents() async {
        await enqueueEventOperation { await self.removeNotifications(withPrefix: "timeline.event.") }
        refreshStatus()
    }

    func refreshScheduledReminders(_ reminders: [ReminderItem]) async {
        guard isEnabled else { return }
        authorizationStatus = await center.notificationSettings().authorizationStatus
        guard canSchedule else {
            lastError = "Notisbehörigheten är avstängd i iOS-inställningarna."
            return
        }
        await enqueueReminderOperation { await self.performReminderSchedule(reminders) }
    }

    func refreshScheduledEvents(_ events: [AgendaItem]) async {
        guard eventNotificationsEnabled else { return }
        authorizationStatus = await center.notificationSettings().authorizationStatus
        guard canSchedule else {
            lastError = "Notisbehörigheten är avstängd i iOS-inställningarna."
            return
        }
        await enqueueEventOperation { await self.performEventSchedule(events) }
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
                let parts = Calendar.current.dateComponents([.hour, .minute], from: dueDate)
                let notificationDate = parts.hour == 0 && parts.minute == 0
                    ? Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: dueDate) ?? dueDate
                    : dueDate
                guard notificationDate > now else { return nil }
                return (item, notificationDate)
            }
            .sorted { $0.1 < $1.1 }
            .prefix(60)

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
            let notificationDate: Date
            if item.isAllDay {
                notificationDate = Calendar.current.date(
                    bySettingHour: 9, minute: 0, second: 0,
                    of: Calendar.current.startOfDay(for: item.start)
                ) ?? item.start
            } else {
                notificationDate = item.start.addingTimeInterval(TimeInterval(-eventLeadTimeMinutes * 60))
            }
            guard notificationDate > now else { return nil }
            return (item, notificationDate)
        }
        .sorted { $0.1 < $1.1 }
        .prefix(60)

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
}
