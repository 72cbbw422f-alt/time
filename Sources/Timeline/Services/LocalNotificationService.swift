import Foundation
import UserNotifications
import Observation

@MainActor
protocol NotificationRequestManaging {
    func pendingNotificationRequests() async -> [UNNotificationRequest]
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
}

@MainActor
private final class SystemNotificationRequestManager: NotificationRequestManaging {
    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter) {
        self.center = center
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests()
    }

    func add(_ request: UNNotificationRequest) async throws {
        try await center.add(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
}

@MainActor
@Observable
final class LocalNotificationService {
    private let center: UNUserNotificationCenter
    private let requestManager: any NotificationRequestManaging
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

    init(requestManager: (any NotificationRequestManaging)? = nil) {
        let notificationCenter = UNUserNotificationCenter.current()
        self.center = notificationCenter
        self.requestManager = requestManager ?? SystemNotificationRequestManager(center: notificationCenter)
        refreshStatus()
    }

    var canSchedule: Bool {
        authorizationStatus == .authorized || authorizationStatus == .provisional
    }

    /// Requests notification permission independently from calendar/reminder data access.
    /// This lets the user grant notification permission before enabling either schedule.
    @discardableResult
    func requestAuthorization() async -> Bool {
        lastError = nil
        statusRequestRevision &+= 1
        let revision = statusRequestRevision
        let granted = await requestPermissionIfNeeded(isCurrent: { revision == self.statusRequestRevision })
        guard revision == statusRequestRevision else { return false }
        refreshStatus()
        return granted
    }

    func refreshStatus() {
        statusRequestRevision &+= 1
        let revision = statusRequestRevision
        Task { @MainActor in
            let settings = await center.notificationSettings()
            guard revision == statusRequestRevision else { return }
            authorizationStatus = settings.authorizationStatus

            let requests = await requestManager.pendingNotificationRequests()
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
        let previousEnabled = isEnabled
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "timeline.reminderNotificationsEnabled")
        var scheduleSucceeded = true
        await enqueueReminderOperation {
            guard revision == self.reminderRequestRevision else {
                scheduleSucceeded = false
                return
            }
            if enabled {
                scheduleSucceeded = await self.performReminderSchedule(reminders, isCurrent: { revision == self.reminderRequestRevision })
            } else {
                await self.removeAllNotifications(withPrefix: "timeline.reminder.")
            }
        }
        guard revision == reminderRequestRevision else { return false }
        if enabled && !scheduleSucceeded {
            // Do not leave the setting enabled when iOS rejected the new schedule.
            isEnabled = previousEnabled
            UserDefaults.standard.set(previousEnabled, forKey: "timeline.reminderNotificationsEnabled")
        }
        refreshStatus()
        return scheduleSucceeded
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
        let previousEnabled = eventNotificationsEnabled
        eventNotificationsEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "timeline.eventNotificationsEnabled")
        var scheduleSucceeded = true
        await enqueueEventOperation {
            guard revision == self.eventRequestRevision else {
                scheduleSucceeded = false
                return
            }
            if enabled {
                scheduleSucceeded = await self.performEventSchedule(events, isCurrent: { revision == self.eventRequestRevision })
            } else {
                await self.removeAllNotifications(withPrefix: "timeline.event.")
            }
        }
        guard revision == eventRequestRevision else { return false }
        if enabled && !scheduleSucceeded {
            // Keep the preference consistent with the schedule iOS actually accepted.
            eventNotificationsEnabled = previousEnabled
            UserDefaults.standard.set(previousEnabled, forKey: "timeline.eventNotificationsEnabled")
        }
        refreshStatus()
        return scheduleSucceeded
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
            await self.performReminderSchedule(reminders, isCurrent: { revision == self.reminderRequestRevision })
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
            await self.performEventSchedule(events, isCurrent: { revision == self.eventRequestRevision })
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

    @discardableResult
    private func performReminderSchedule(
        _ reminders: [ReminderItem],
        isCurrent: @MainActor () -> Bool
    ) async -> Bool {
        let upcoming = NotificationSchedulePlanner.reminders(
            reminders,
            now: .now,
            calendar: .current,
            limit: Self.maximumScheduledReminders
        )
        let prefix = "timeline.reminder."
        let desiredIdentifiers = Set(upcoming.map { prefix + $0.item.id })
        let previousRequests = await pendingRequests(withPrefix: prefix)
        var didFailToAddRequest = false

        for (item, date) in upcoming {
            guard isCurrent() else {
                await restoreRequests(previousRequests, identifiers: desiredIdentifiers)
                refreshStatus()
                return false
            }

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
                try await requestManager.add(UNNotificationRequest(
                    identifier: prefix + item.id,
                    content: content,
                    trigger: trigger
                ))
            } catch {
                didFailToAddRequest = true
                lastError = error.localizedDescription
                break
            }
        }

        guard isCurrent(), !didFailToAddRequest else {
            await restoreRequests(previousRequests, identifiers: desiredIdentifiers)
            refreshStatus()
            return false
        }

        let currentRequests = await requestManager.pendingNotificationRequests()
        guard isCurrent() else {
            await restoreRequests(previousRequests, identifiers: desiredIdentifiers)
            refreshStatus()
            return false
        }
        let obsoleteIdentifiers = NotificationScheduleTransaction.obsoleteIdentifiers(
            existingIdentifiers: Set(currentRequests.map(\.identifier)),
            prefix: prefix,
            keeping: desiredIdentifiers
        )
        requestManager.removePendingNotificationRequests(withIdentifiers: Array(obsoleteIdentifiers))
        refreshStatus()
        return true
    }

    @discardableResult
    private func performEventSchedule(
        _ events: [AgendaItem],
        isCurrent: @MainActor () -> Bool
    ) async -> Bool {
        let upcoming = NotificationSchedulePlanner.events(
            events,
            now: .now,
            leadTimeMinutes: eventLeadTimeMinutes,
            calendar: .current,
            limit: Self.maximumScheduledEvents
        )
        let prefix = "timeline.event."
        let desiredIdentifiers = Set(upcoming.map { prefix + $0.item.id })
        let previousRequests = await pendingRequests(withPrefix: prefix)
        var didFailToAddRequest = false

        for (item, date) in upcoming {
            guard isCurrent() else {
                await restoreRequests(previousRequests, identifiers: desiredIdentifiers)
                refreshStatus()
                return false
            }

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
                try await requestManager.add(UNNotificationRequest(
                    identifier: prefix + item.id,
                    content: content,
                    trigger: trigger
                ))
            } catch {
                didFailToAddRequest = true
                lastError = error.localizedDescription
                break
            }
        }

        guard isCurrent(), !didFailToAddRequest else {
            await restoreRequests(previousRequests, identifiers: desiredIdentifiers)
            refreshStatus()
            return false
        }

        let currentRequests = await requestManager.pendingNotificationRequests()
        guard isCurrent() else {
            await restoreRequests(previousRequests, identifiers: desiredIdentifiers)
            refreshStatus()
            return false
        }
        let obsoleteIdentifiers = NotificationScheduleTransaction.obsoleteIdentifiers(
            existingIdentifiers: Set(currentRequests.map(\.identifier)),
            prefix: prefix,
            keeping: desiredIdentifiers
        )
        requestManager.removePendingNotificationRequests(withIdentifiers: Array(obsoleteIdentifiers))
        refreshStatus()
        return true
    }

    private func pendingRequests(withPrefix prefix: String) async -> [UNNotificationRequest] {
        let requests = await requestManager.pendingNotificationRequests()
        return requests.filter { $0.identifier.hasPrefix(prefix) }
    }

    /// Restores only identifiers touched by this scheduling attempt. Older requests
    /// that were not replaced remain pending throughout the transaction.
    private func restoreRequests(_ previous: [UNNotificationRequest], identifiers: Set<String>) async {
        let previousByIdentifier = Dictionary(uniqueKeysWithValues: previous.map { ($0.identifier, $0) })
        let rollback = NotificationScheduleTransaction.identifiersToRestore(
            previousIdentifiers: Set(previousByIdentifier.keys),
            touchedIdentifiers: identifiers
        )
        requestManager.removePendingNotificationRequests(withIdentifiers: Array(rollback.remove))

        for identifier in rollback.restore {
            guard let request = previousByIdentifier[identifier] else { continue }
            do {
                try await requestManager.add(request)
            } catch {
                lastError = "Kunde inte återställa en tidigare notis: \(error.localizedDescription)"
            }
        }
    }

    private func removeNotifications(withPrefix prefix: String) async {
        await removeNotifications(withPrefix: prefix, keeping: [])
    }

    private func removeNotifications(withPrefix prefix: String, keeping identifiersToKeep: Set<String>) async {
        let requests = await requestManager.pendingNotificationRequests()
        let identifiers = requests
            .filter { $0.identifier.hasPrefix(prefix) && !identifiersToKeep.contains($0.identifier) }
            .map(\.identifier)
        requestManager.removePendingNotificationRequests(withIdentifiers: identifiers)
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
