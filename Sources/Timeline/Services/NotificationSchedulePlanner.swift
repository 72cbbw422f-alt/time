import Foundation

/// Pure selection logic for local notifications. Keeping this separate from
/// UserNotifications makes filtering, ordering and capacity deterministic in tests.
enum NotificationSchedulePlanner {
    static func reminders(
        _ reminders: [ReminderItem],
        now: Date,
        calendar: Calendar,
        limit: Int = 30
    ) -> [(item: ReminderItem, date: Date)] {
        guard limit > 0 else { return [] }
        return reminders
            .filter { !$0.isCompleted }
            .compactMap { item -> (item: ReminderItem, date: Date)? in
                guard let dueDate = item.dueDate,
                      let notificationDate = ReminderNotificationDate.resolve(
                        dueDate: dueDate,
                        hasTime: item.hasTime,
                        calendar: calendar
                      ),
                      notificationDate > now else {
                    return nil
                }
                return (item, notificationDate)
            }
            .sorted { $0.date < $1.date }
            .prefix(limit)
            .map { $0 }
    }

    static func events(
        _ events: [AgendaItem],
        now: Date,
        leadTimeMinutes: Int,
        calendar: Calendar,
        limit: Int = 30
    ) -> [(item: AgendaItem, date: Date)] {
        guard limit > 0 else { return [] }
        return events
            .compactMap { item -> (item: AgendaItem, date: Date)? in
                guard let notificationDate = EventNotificationDate.resolve(
                    start: item.start,
                    isAllDay: item.isAllDay,
                    leadTimeMinutes: leadTimeMinutes,
                    calendar: calendar
                ),
                notificationDate > now else {
                    return nil
                }
                return (item, notificationDate)
            }
            .sorted { $0.date < $1.date }
            .prefix(limit)
            .map { $0 }
    }
}
