import Foundation

/// Builds an event interval from a selected local date and two clock times.
/// An end clock time earlier than the start means the event ends the next day.
/// Equal clock times are rejected as ambiguous (zero or 24 hours).
///
/// Nonexistent local times inside a spring-forward gap are shifted by the
/// size of that gap (02:30 becomes 03:30 in Stockholm). Repeated autumn
/// times use the first occurrence.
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
            let expected = calendar.dateComponents([.year, .month, .day], from: day)
            let actual = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: exact)
            if actual.year == expected.year,
               actual.month == expected.month,
               actual.day == expected.day,
               actual.hour == hour,
               actual.minute == minute {
                return exact
            }
        }

        // Represent the intended wall-clock time on a UTC timeline. This lets
        // us compare it with the wall-clock interval skipped by a DST jump.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let dateParts = calendar.dateComponents([.year, .month, .day], from: day)
        var intendedParts = DateComponents()
        intendedParts.year = dateParts.year
        intendedParts.month = dateParts.month
        intendedParts.day = dateParts.day
        intendedParts.hour = hour
        intendedParts.minute = minute
        guard let intendedWallTime = utc.date(from: intendedParts) else {
            return nil
        }

        let timeZone = calendar.timeZone
        let searchStart = day.addingTimeInterval(-1)
        if let transition = timeZone.nextDaylightSavingTimeTransition(after: searchStart) {
            let beforeOffset = timeZone.secondsFromGMT(for: transition.addingTimeInterval(-1))
            let afterOffset = timeZone.secondsFromGMT(for: transition.addingTimeInterval(1))
            let gap = afterOffset - beforeOffset

            if gap > 0 {
                let skippedWallStart = transition.addingTimeInterval(TimeInterval(beforeOffset))
                let skippedWallEnd = transition.addingTimeInterval(TimeInterval(afterOffset))
                if intendedWallTime >= skippedWallStart && intendedWallTime < skippedWallEnd {
                    // Preserve the position within the skipped interval. For
                    // example, 02:30 in a one-hour gap maps to transition + 30m,
                    // which is 03:30 local time after the clock jumps forward.
                    return transition.addingTimeInterval(
                        intendedWallTime.timeIntervalSince(skippedWallStart)
                    )
                }
            }
        }

        // Retain a deterministic fallback for calendars with non-DST
        // discontinuities that Foundation can still resolve.
        return calendar.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: day,
            matchingPolicy: .nextTime,
            repeatedTimePolicy: .first,
            direction: .forward
        )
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
