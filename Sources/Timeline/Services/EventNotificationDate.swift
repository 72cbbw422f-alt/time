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

        guard leadTimeMinutes >= 0 else { return nil }

        // Convert before multiplying so an unusually large Int cannot overflow
        // during integer arithmetic and produce an invalid notification date.
        let leadTimeSeconds = TimeInterval(leadTimeMinutes) * 60
        guard leadTimeSeconds.isFinite else { return nil }
        return start.addingTimeInterval(-leadTimeSeconds)
    }
}
