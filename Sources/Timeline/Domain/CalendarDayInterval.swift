import Foundation

/// A half-open local calendar-day interval: [start, end).
/// An event ending exactly at midnight belongs to the preceding day only.
struct CalendarDayInterval: Equatable {
    let start: Date
    let end: Date

    init(containing date: Date, calendar: Calendar) {
        let start = calendar.startOfDay(for: date)
        self.start = start
        self.end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
    }

    func overlaps(start eventStart: Date, end eventEnd: Date) -> Bool {
        eventStart < end && eventEnd > start
    }

    /// Uses the same fallback durations as planning when a source omits an end date.
    func overlaps(_ event: AgendaItem, calendar: Calendar) -> Bool {
        let fallbackEnd = event.isAllDay
            ? (calendar.date(byAdding: .day, value: 1, to: event.start) ?? event.start.addingTimeInterval(24 * 60 * 60))
            : event.start.addingTimeInterval(60 * 60)
        let eventEnd = event.end ?? fallbackEnd
        return overlaps(start: event.start, end: eventEnd)
    }
}
