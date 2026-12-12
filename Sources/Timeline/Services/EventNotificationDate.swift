import Foundation

/// Resolves the local notification fire date for a calendar event.
enum EventNotificationDate {
    static func resolve(
        start: Date,
        isAllDay: Bool,
        leadTimeMinutes: Int,
        calendar: Calendar
    ) -> Date? {
        if isAllDay {
            return calendar.date(
                bySettingHour: 9,
                minute: 0,
                second: 0,
                of: calendar.startOfDay(for: start)
            )
        }

        return start.addingTimeInterval(TimeInterval(-leadTimeMinutes * 60))
    }
}
