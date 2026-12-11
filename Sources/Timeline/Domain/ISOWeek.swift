import Foundation

enum ISOWeek {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.locale = Locale(identifier: "sv_SE")
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    static func number(for date: Date) -> Int {
        calendar.component(.weekOfYear, from: date)
    }

    static func weekYear(for date: Date) -> Int {
        calendar.component(.yearForWeekOfYear, from: date)
    }

    static func startDate(containing date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start
            ?? calendar.startOfDay(for: date)
    }

    static func label(for date: Date) -> String {
        "v. \(number(for: date))"
    }

    static func weekRangeLabel(for date: Date) -> String {
        let start = startDate(containing: date)
        let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
        let formatter = DateIntervalFormatter()
        formatter.locale = Locale(identifier: "sv_SE")
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: start, to: end)
    }
}
