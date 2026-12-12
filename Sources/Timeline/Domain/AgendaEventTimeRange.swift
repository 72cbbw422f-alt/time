import Foundation

/// Builds an event interval from a selected date and two clock times.
/// An end time earlier than the start time means the event ends the next day.
/// Equal clock times are rejected to avoid guessing between zero and 24 hours.
struct AgendaEventTimeRange: Equatable {
    let start: Date
    let end: Date

    static func make(
        date: Date,
        startTime: Date,
        endTime: Date,
        calendar: Calendar
    ) -> AgendaEventTimeRange? {
        let startComponents = calendar.dateComponents([.hour, .minute], from: startTime)
        let endComponents = calendar.dateComponents([.hour, .minute], from: endTime)
        guard startComponents.hour != endComponents.hour ||
              startComponents.minute != endComponents.minute else {
            return nil
        }

        let dayStart = calendar.startOfDay(for: date)
        guard let start = calendar.date(byAdding: startComponents, to: dayStart),
              var end = calendar.date(byAdding: endComponents, to: dayStart) else {
            return nil
        }

        if end <= start {
            guard let nextDayEnd = calendar.date(byAdding: .day, value: 1, to: end) else {
                return nil
            }
            end = nextDayEnd
        }
        guard end > start else { return nil }
        return AgendaEventTimeRange(start: start, end: end)
    }
}
