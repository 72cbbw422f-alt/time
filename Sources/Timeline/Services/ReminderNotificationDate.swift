import Foundation

enum ReminderNotificationDate {
    static func resolve(dueDate: Date, hasTime: Bool, calendar: Calendar) -> Date? {
        guard !hasTime else { return dueDate }
        return calendar.date(
            bySettingHour: 9,
            minute: 0,
            second: 0,
            of: calendar.startOfDay(for: dueDate)
        )
    }
}
