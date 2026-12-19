import Foundation

enum AgendaCategory: String, CaseIterable, Identifiable {
    case work
    case focus
    case family
    case personal
    case health

    var id: String { rawValue }
}

struct AgendaItem: Identifiable, Hashable {
    let id: String
    let title: String
    let start: Date
    let end: Date?
    let detail: String?
    let locationTitle: String?
    let locationLatitude: Double?
    let locationLongitude: Double?
    let category: AgendaCategory
    let isAllDay: Bool
    let calendarColorHex: String?
    let calendarIdentifier: String?
    let recurrenceFrequency: String?
    let recurrenceInterval: Int
    let eventIdentifier: String?
    let occurrenceDate: Date?
    let isDetachedOccurrence: Bool

    /// Resolves a missing end using calendar arithmetic for all-day events.
    /// A calendar day may be 23 or 25 hours across daylight-saving transitions.
    func resolvedEndDate(using calendar: Calendar) -> Date {
        if let end { return end }
        if isAllDay {
            return calendar.date(byAdding: .day, value: 1, to: start)
                ?? start.addingTimeInterval(24 * 60 * 60)
        }
        return start.addingTimeInterval(60 * 60)
    }

    /// True for a normal recurring occurrence and for an occurrence EventKit
    /// has detached after it was moved or edited independently.
    var isRecurringOccurrence: Bool {
        recurrenceFrequency != nil || isDetachedOccurrence
    }

    init(
        id: String = UUID().uuidString,
        title: String,
        start: Date,
        end: Date? = nil,
        detail: String? = nil,
        locationTitle: String? = nil,
        locationLatitude: Double? = nil,
        locationLongitude: Double? = nil,
        category: AgendaCategory,
        isAllDay: Bool = false,
        calendarColorHex: String? = nil,
        calendarIdentifier: String? = nil,
        recurrenceFrequency: String? = nil,
        recurrenceInterval: Int = 1,
        eventIdentifier: String? = nil,
        occurrenceDate: Date? = nil,
        isDetachedOccurrence: Bool = false
    ) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.detail = detail
        self.locationTitle = locationTitle
        self.locationLatitude = locationLatitude
        self.locationLongitude = locationLongitude
        self.category = category
        self.isAllDay = isAllDay
        self.calendarColorHex = calendarColorHex
        self.calendarIdentifier = calendarIdentifier
        self.recurrenceFrequency = recurrenceFrequency
        self.recurrenceInterval = max(1, recurrenceInterval)
        self.eventIdentifier = eventIdentifier
        self.occurrenceDate = occurrenceDate
        self.isDetachedOccurrence = isDetachedOccurrence
    }
}

enum AgendaPreviewData {
    static func items(relativeTo today: Date = .now) -> [AgendaItem] {
        let calendar = Calendar.current
        func date(_ dayOffset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: today)) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        return [
            AgendaItem(title: "Morgonmöte", start: date(0, 8, 30), end: date(0, 9, 0), category: .work),
            AgendaItem(title: "Fokuserat arbete", start: date(0, 9, 30), end: date(0, 11), detail: "Egen tid", category: .focus),
            AgendaItem(title: "Lunchmöte", start: date(0, 11, 30), end: date(0, 12, 30), detail: "Storgatan 14", category: .family),
            AgendaItem(title: "Planering", start: date(0, 13), end: date(0, 14), category: .work),
            AgendaItem(title: "Träning", start: date(0, 15, 30), end: date(0, 16, 30), category: .health),
            AgendaItem(title: "Team-möte", start: date(1, 9), end: date(1, 10), category: .work),
            AgendaItem(title: "Läkarbesök", start: date(1, 12), end: date(1, 12, 45), category: .personal),
            AgendaItem(title: "Projektgenomgång", start: date(2, 14), end: date(2, 15), category: .focus),
            AgendaItem(title: "Familjelunch", start: date(3, 13), end: date(3, 15), category: .family)
        ]
    }
}
