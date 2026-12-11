import Foundation
import UserNotifications
import Observation

@MainActor
@Observable
final class LocalNotificationService {
    private let center = UNUserNotificationCenter.current()
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    private(set) var isEnabled = UserDefaults.standard.bool(forKey: "timeline.reminderNotificationsEnabled")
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
                    Task { @MainActor in self?.pendingCount = requests.filter { $0.identifier.hasPrefix("timeline.reminder.") }.count }
                }
            }
        }
    }

    @discardableResult
    func setEnabled(_ enabled: Bool, reminders: [ReminderItem]) async -> Bool {
        lastError = nil
        if enabled {
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                let settings = await center.notificationSettings()
                authorizationStatus = settings.authorizationStatus
                guard granted else {
                    isEnabled = false
                    UserDefaults.standard.set(false, forKey: "timeline.reminderNotificationsEnabled")
                    lastError = "Notiser är inte tillåtna. Aktivera dem för TIMELINE i iOS-inställningarna."
                    await removeScheduledNotifications()
                    return false
                }
            } catch {
                lastError = error.localizedDescription
                return false
            }
        }

        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "timeline.reminderNotificationsEnabled")
        if enabled {
            await schedule(reminders)
        } else {
            await removeScheduledNotifications()
        }
        return true
    }

    func refreshScheduledReminders(_ reminders: [ReminderItem]) async {
        guard isEnabled else { return }
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus
        guard canSchedule else {
            lastError = "Notisbehörigheten är avstängd i iOS-inställningarna."
            return
        }
        await schedule(reminders)
    }

    private func schedule(_ reminders: [ReminderItem]) async {
        await removeScheduledNotifications()
        let now = Date.now
        let upcoming = reminders
            .filter { !$0.isCompleted }
            .compactMap { item -> (ReminderItem, Date)? in
                guard let dueDate = item.dueDate else { return nil }
                let notificationDate: Date
                let parts = Calendar.current.dateComponents([.hour, .minute], from: dueDate)
                if parts.hour == 0 && parts.minute == 0 {
                    notificationDate = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: dueDate) ?? dueDate
                } else {
                    notificationDate = dueDate
                }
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
            let request = UNNotificationRequest(
                identifier: "timeline.reminder.\(item.id)",
                content: content,
                trigger: trigger
            )
            do {
                try await center.add(request)
            } catch {
                lastError = error.localizedDescription
            }
        }
        refreshStatus()
    }

    private func removeScheduledNotifications() async {
        let requests = await center.pendingNotificationRequests()
        let identifiers = requests
            .filter { $0.identifier.hasPrefix("timeline.reminder.") }
            .map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        pendingCount = 0
    }
}
