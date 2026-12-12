import Foundation

/// Builds an event interval from a selected local date and two clock times.
/// An end clock time earlier than the start means the event ends the next day.
/// Equal clock times are rejected as ambiguous (zero or 24 hours).
///
/// DST policy is explicit: nonexistent local times move forward through the
/// spring-forward gap while retaining the selected minute offset; repeated
/// local times use the first occurrence.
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
        guard let startHour = startComponents.hour,
              let startMinute = startComponents.minute,
              let endHour = endComponents.hour,
              let endMinute = endComponents.minute else {
            return nil
        }
        guard startHour != endHour || startMinute != endMinute else {
            return nil
        }

        let dayStart = calendar.startOfDay(for: date)
        guard let start = resolveClockTime(
            hour: startHour,
            minute: startMinute,
            on: dayStart,
            calendar: calendar
        ) else {
            return nil
        }

        let isOvernight = endHour < startHour || (endHour == startHour && endMinute < startMinute)
        let endDay: Date
        if isOvernight {
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
                return nil
            }
            endDay = nextDay
        } else {
            endDay = dayStart
        }

        guard let end = resolveClockTime(
            hour: endHour,
            minute: endMinute,
            on: endDay,
            calendar: calendar
        ), end > start else {
            return nil
        }
        return AgendaEventTimeRange(start: start, end: end)
    }

    /// Resolves an exact local clock time where possible. If the time is
    /// inside a spring-forward gap, Calendar's nextTime policy finds the
    /// first valid clock time; adding the requested minute preserves the
    /// smaller clock component (for example, 02:30 becomes 03:30).
    private static func resolveClockTime(
        hour: Int,
        minute: Int,
        on day: Date,
        calendar: Calendar
    ) -> Date? {
        if let exact = calendar.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: day,
            matchingPolicy: .strict,
            repeatedTimePolicy: .first,
            direction: .forward
        ) {
            return exact
        }

        guard let firstValidTime = calendar.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: day,
            matchingPolicy: .nextTime,
            repeatedTimePolicy: .first,
            direction: .forward
        ) else {
            return nil
        }

        return calendar.date(byAdding: .minute, value: minute, to: firstValidTime)
    }

    /// Builds the exclusive one-day interval used by EventKit for an all-day event.
    static func allDay(on date: Date, calendar: Calendar) -> AgendaEventTimeRange? {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start), end > start else {
            return nil
        }
        return AgendaEventTimeRange(start: start, end: end)
    }
}
