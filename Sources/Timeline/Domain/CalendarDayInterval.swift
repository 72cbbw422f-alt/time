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

    /// Uses the shared event-end fallback so all calendar views agree.
    func overlaps(_ event: AgendaItem, calendar: Calendar) -> Bool {
        overlaps(start: event.start, end: event.resolvedEndDate(using: calendar))
    }
}
