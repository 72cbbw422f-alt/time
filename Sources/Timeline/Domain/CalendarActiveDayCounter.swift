import Foundation

/// Counts distinct calendar days touched by events within one month.
/// Each event is clipped to the month before iterating, so a long-running
/// event cannot force work proportional to its entire historical duration.
enum CalendarActiveDayCounter {
    static func count(_ events: [AgendaItem], in monthDate: Date, calendar: Calendar) -> Int {
        guard let interval = calendar.dateInterval(of: .month, for: monthDate) else { return 0 }
        var activeDays = Set<Date>()

        for event in events {
            let resolvedEnd = event.resolvedEndDate(using: calendar)
            let lastIncluded = resolvedEnd > event.start
                ? resolvedEnd.addingTimeInterval(-1)
                : event.start
            let firstDay = max(calendar.startOfDay(for: event.start), interval.start)
            let lastDay = min(calendar.startOfDay(for: lastIncluded), interval.end.addingTimeInterval(-1))

            guard firstDay <= lastDay else { continue }
            var day = firstDay
            while day <= lastDay {
                activeDays.insert(day)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { break }
                day = next
            }
        }

        return activeDays.count
    }
}
