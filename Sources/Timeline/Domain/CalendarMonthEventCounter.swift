import Foundation

/// Counts events intersecting a calendar month using a half-open interval [start, end).
/// Event end-date fallbacks are shared with the rest of the calendar domain.
enum CalendarMonthEventCounter {
    static func count(
        _ events: [AgendaItem],
        in monthDate: Date,
        calendar: Calendar
    ) -> Int {
        guard let interval = calendar.dateInterval(of: .month, for: monthDate) else {
            return 0
        }

        return events.filter { event in
            event.start < interval.end &&
            event.resolvedEndDate(using: calendar) > interval.start
        }.count
    }
}
