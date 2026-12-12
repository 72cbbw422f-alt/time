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


/// Builds EventKit due-date components without accidentally turning a date-only
/// reminder into a timed reminder at midnight.
enum ReminderDueDateComponents {
    static func make(from date: Date, hasTime: Bool, calendar: Calendar) -> DateComponents {
        calendar.dateComponents(
            hasTime ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day],
            from: date
        )
    }
}
