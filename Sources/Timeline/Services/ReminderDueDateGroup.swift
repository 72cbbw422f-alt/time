import Foundation

enum ReminderDueDateGroup: Equatable {
    case overdue
    case today
    case upcoming
    case undated

    static func classify(dueDate: Date?, hasTime: Bool, now: Date, calendar: Calendar) -> ReminderDueDateGroup {
        guard let dueDate else { return .undated }
        let startOfToday = calendar.startOfDay(for: now)

        if calendar.isDate(dueDate, inSameDayAs: now) {
            if hasTime && dueDate < now { return .overdue }
            return .today
        }

        if dueDate < startOfToday { return .overdue }
        return .upcoming
    }
}
