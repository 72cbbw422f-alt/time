import Foundation

enum CalendarPeriodNavigation {
    static func addingMonths(_ amount: Int, to date: Date, calendar: Calendar) -> Date? {
        let source = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        guard
            let year = source.year,
            let month = source.month,
            let day = source.day,
            let monthStart = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
            let targetStart = calendar.date(byAdding: .month, value: amount, to: monthStart),
            let targetRange = calendar.range(of: .day, in: .month, for: targetStart)
        else { return nil }

        var target = calendar.dateComponents([.year, .month], from: targetStart)
        target.day = min(day, targetRange.count)
        target.hour = source.hour
        target.minute = source.minute
        target.second = source.second
        return calendar.date(from: target)
    }

    static func addingYears(_ amount: Int, to date: Date, calendar: Calendar) -> Date? {
        let source = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        guard
            let year = source.year,
            let month = source.month,
            let day = source.day,
            let targetMonth = calendar.date(from: DateComponents(year: year + amount, month: month, day: 1)),
            let targetRange = calendar.range(of: .day, in: .month, for: targetMonth)
        else { return nil }

        var target = DateComponents()
        target.year = year + amount
        target.month = month
        target.day = min(day, targetRange.count)
        target.hour = source.hour
        target.minute = source.minute
        target.second = source.second
        return calendar.date(from: target)
    }
}
