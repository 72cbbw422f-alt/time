import EventKit
import CoreLocation
import Foundation
import Observation
import UIKit

enum CalendarAccessState: Equatable {
    case notDetermined
    case fullAccess
    case writeOnly
    case denied
    case restricted
    case unknown

    init(status: EKAuthorizationStatus) {
        switch status {
        case .notDetermined: self = .notDetermined
        case .fullAccess, .authorized: self = .fullAccess
        case .writeOnly: self = .writeOnly
        case .denied: self = .denied
        case .restricted: self = .restricted
        @unknown default: self = .unknown
        }
    }

    var canReadEvents: Bool {
        self == .fullAccess
    }

    var userFacingMessage: String {
        switch self {
        case .notDetermined:
            "Anslut Apple Kalender för att visa dina händelser."
        case .fullAccess:
            ""
        case .writeOnly:
            "Åtkomsten tillåter bara att skapa händelser. Läsbehörighet krävs för att visa kalendern."
        case .denied:
            "Kalenderåtkomst har nekats. Ändra behörigheten i iOS-inställningarna."
        case .restricted:
            "Kalenderåtkomst begränsas av enheten eller dess inställningar."
        case .unknown:
            "Kalenderbehörigheten kunde inte fastställas. Kontrollera inställningarna och försök igen."
        }
    }
}

enum CalendarContentAvailability: Equatable {
    case accessUnavailable
    case noCalendars
    case allCalendarsHidden
    case noEvents

    static func resolve(
        canReadEvents: Bool,
        calendarCount: Int,
        visibleCalendarCount: Int
    ) -> CalendarContentAvailability {
        guard canReadEvents else { return .accessUnavailable }
        guard calendarCount > 0 else { return .noCalendars }
        guard visibleCalendarCount > 0 else { return .allCalendarsHidden }
        return .noEvents
    }

    var emptyStateTitle: String {
        switch self {
        case .accessUnavailable: "Kalenderåtkomst saknas"
        case .noCalendars: "Inga kalendrar tillgängliga"
        case .allCalendarsHidden: "Alla kalendrar är dolda"
        case .noEvents: "Inga händelser"
        }
    }

    var emptyStateMessage: String {
        switch self {
        case .accessUnavailable:
            "Ge TIMELINE läsbehörighet till Apple Kalender för att visa händelser."
        case .noCalendars:
            "Det finns inga kalendrar att visa på den här enheten."
        case .allCalendarsHidden:
            "Visa minst en kalender i kalenderlistan för att se dess händelser."
        case .noEvents:
            "Den här perioden är fri i dina valda kalendrar."
        }
    }
}

@MainActor
@Observable
final class CalendarAccessService {
    private let eventStore = EKEventStore()

    private(set) var accessState = CalendarAccessState(
        status: EKEventStore.authorizationStatus(for: .event)
    )
    private(set) var lastError: String?

    func refreshAuthorizationStatus() {
        accessState = CalendarAccessState(
            status: EKEventStore.authorizationStatus(for: .event)
        )
    }

    @discardableResult
    func requestFullAccess() async -> Bool {
        lastError = nil

        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            refreshAuthorizationStatus()
            return granted
        } catch {
            lastError = error.localizedDescription
            refreshAuthorizationStatus()
            return false
        }
    }

    var defaultCalendarIdentifier: String? {
        guard accessState.canReadEvents else { return nil }
        return eventStore.defaultCalendarForNewEvents?.calendarIdentifier
    }

    func availableCalendars() -> [EKCalendar] {
        guard accessState.canReadEvents else { return [] }
        return eventStore.calendars(for: .event)
    }

    func calendarTitle(for identifier: String?) -> String? {
        guard accessState.canReadEvents, let identifier else { return nil }
        return eventStore.calendar(withIdentifier: identifier)?.title
    }

    @discardableResult
    func createEvent(_ item: AgendaItem, preferredCalendarIdentifier: String? = nil) -> Bool {
        guard accessState.canReadEvents else {
            lastError = "Full kalenderåtkomst krävs för att skapa händelser."
            return false
        }
        if let end = item.end, end <= item.start {
            lastError = "Sluttiden måste vara senare än starttiden."
            return false
        }
        if item.recurrenceFrequency.flatMap(Self.recurrenceFrequency(from:)) != nil,
           item.recurrenceInterval < 1 {
            lastError = "Upprepningsintervallet måste vara minst 1."
            return false
        }
        let availableCalendars = eventStore.calendars(for: .event)
        let availableIdentifiers = Set(availableCalendars.map(\.calendarIdentifier))
        let resolution = CalendarSelectionResolution.resolve(
            selectedIdentifier: item.calendarIdentifier ?? preferredCalendarIdentifier,
            availableIdentifiers: availableIdentifiers,
            defaultIdentifier: eventStore.defaultCalendarForNewEvents?.calendarIdentifier
        )
        let targetCalendar: EKCalendar
        switch resolution {
        case .selected(let identifier), .systemDefault(let identifier):
            guard let calendar = availableCalendars.first(where: {
                $0.calendarIdentifier == identifier
            }) else {
                lastError = "Den valda kalendern är inte längre tillgänglig. Välj kalender igen innan du sparar."
                return false
            }
            targetCalendar = calendar
        case .selectedCalendarUnavailable:
            lastError = "Den valda kalendern är inte längre tillgänglig. Välj kalender igen innan du sparar."
            return false
        case .systemDefaultUnavailable:
            lastError = "Det finns ingen tillgänglig standardkalender att spara händelsen i."
            return false
        }
        guard targetCalendar.allowsContentModifications else {
            lastError = "Den valda kalendern är skrivskyddad. Välj en kalender där du får skapa händelser."
            return false
        }

        let event = EKEvent(eventStore: eventStore)
        event.title = item.title
        event.startDate = item.start
        event.endDate = item.resolvedEndDate(using: .current)
        event.location = item.locationTitle
        event.notes = item.detail
        if let latitude = item.locationLatitude, let longitude = item.locationLongitude {
            let structuredLocation = EKStructuredLocation(title: item.locationTitle ?? "Plats")
            structuredLocation.geoLocation = CLLocation(latitude: latitude, longitude: longitude)
            event.structuredLocation = structuredLocation
        } else {
            event.structuredLocation = nil
        }
        event.calendar = targetCalendar
        event.isAllDay = item.isAllDay
        if let frequency = item.recurrenceFrequency.flatMap(Self.recurrenceFrequency(from:)) {
            event.addRecurrenceRule(EKRecurrenceRule(
                recurrenceWith: frequency,
                interval: item.recurrenceInterval,
                end: nil
            ))
        }

        do {
            try eventStore.save(event, span: .thisEvent)
            lastError = nil
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func updateEvent(_ item: AgendaItem, originalItem: AgendaItem) -> Bool {
        guard accessState.canReadEvents else {
            lastError = "Full kalenderåtkomst krävs för att ändra händelser."
            return false
        }
        if let end = item.end, end <= item.start {
            lastError = "Sluttiden måste vara senare än starttiden."
            return false
        }
        guard item.id == originalItem.id,
              let event = findEvent(for: originalItem) else {
            lastError = "Det valda tillfället kunde inte hittas i Apple Kalender. Uppdatera agendan och öppna det igen."
            return false
        }

        // Re-read immediately before writing. Never overwrite a change made elsewhere
        // after this editor was opened.
        guard matchesSnapshot(event, item: originalItem) else {
            lastError = "Händelsen har ändrats i Apple Kalender sedan du öppnade den. Dina ändringar sparades inte. Uppdatera agendan och öppna händelsen igen."
            return false
        }
        guard event.calendar.allowsContentModifications else {
            lastError = "Händelsen ligger i en skrivskyddad kalender och kan inte ändras här."
            return false
        }

        if let requestedCalendarIdentifier = item.calendarIdentifier,
           requestedCalendarIdentifier != event.calendar.calendarIdentifier {
            guard let targetCalendar = eventStore.calendars(for: .event).first(where: {
                $0.calendarIdentifier == requestedCalendarIdentifier
            }), targetCalendar.allowsContentModifications else {
                lastError = "Den valda kalendern är inte tillgänglig eller är skrivskyddad."
                return false
            }
            event.calendar = targetCalendar
        }

        event.title = item.title
        event.startDate = item.start
        event.endDate = item.resolvedEndDate(using: .current)
        event.location = item.locationTitle
        event.notes = item.detail
        if let latitude = item.locationLatitude, let longitude = item.locationLongitude {
            let structuredLocation = EKStructuredLocation(title: item.locationTitle ?? "Plats")
            structuredLocation.geoLocation = CLLocation(latitude: latitude, longitude: longitude)
            event.structuredLocation = structuredLocation
        } else {
            event.structuredLocation = nil
        }
        event.isAllDay = item.isAllDay

        do {
            try eventStore.save(event, span: .thisEvent)
            lastError = nil
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func deleteEvent(_ item: AgendaItem) -> Bool {
        guard accessState.canReadEvents else {
            lastError = "Full kalenderåtkomst krävs för att ta bort händelser."
            return false
        }
        guard let event = findEvent(for: item) else {
            lastError = "Det valda tillfället kunde inte hittas i Apple Kalender. Uppdatera agendan och försök igen."
            return false
        }
        guard matchesSnapshot(event, item: item) else {
            lastError = "Händelsen har ändrats i Apple Kalender sedan agendan hämtades. Den togs inte bort. Uppdatera agendan och försök igen."
            return false
        }
        guard event.calendar.allowsContentModifications else {
            lastError = "Händelsen ligger i en skrivskyddad kalender och kan inte tas bort här."
            return false
        }

        do {
            try eventStore.remove(event, span: .thisEvent)
            lastError = nil
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    private static func matchesLocationCoordinates(
        _ coordinate: CLLocationCoordinate2D?,
        latitude: Double?,
        longitude: Double?
    ) -> Bool {
        guard let latitude, let longitude else {
            return coordinate == nil
        }
        guard let coordinate else { return false }
        return coordinate.latitude == latitude && coordinate.longitude == longitude
    }

    private func matchesSnapshot(_ event: EKEvent, item: AgendaItem) -> Bool {
        (event.title ?? "") == item.title &&
        event.startDate == item.start &&
        event.endDate == (item.resolvedEndDate(using: .current)) &&
        event.location == item.locationTitle &&
        event.notes == item.detail &&
        Self.matchesLocationCoordinates(
            event.structuredLocation?.geoLocation?.coordinate,
            latitude: item.locationLatitude,
            longitude: item.locationLongitude
        ) &&
        event.isAllDay == item.isAllDay &&
        event.calendar.calendarIdentifier == item.calendarIdentifier &&
        event.occurrenceDate == item.occurrenceDate &&
        event.isDetached == item.isDetachedOccurrence &&
        (event.recurrenceRules?.first.map { Self.recurrenceName($0.frequency) }) == item.recurrenceFrequency &&
        (event.recurrenceRules?.first?.interval ?? 1) == item.recurrenceInterval
    }

    private func findEvent(for item: AgendaItem) -> EKEvent? {
        guard let identifier = item.eventIdentifier else { return nil }
        let searchStart = item.start.addingTimeInterval(-86_400)
        let searchEnd = item.start.addingTimeInterval(86_400)
        let selectedCalendar: EKCalendar?
        if let calendarIdentifier = item.calendarIdentifier {
            guard let calendar = eventStore.calendars(for: .event).first(where: {
                $0.calendarIdentifier == calendarIdentifier
            }) else {
                // The original calendar is no longer available. Never broaden
                // the lookup to every calendar and risk matching another event.
                return nil
            }
            selectedCalendar = calendar
        } else {
            // Older/local preview items may not carry a calendar identifier.
            selectedCalendar = nil
        }
        let predicate = eventStore.predicateForEvents(
            withStart: searchStart,
            end: searchEnd,
            calendars: selectedCalendar.map { [$0] }
        )
        let identity = EventOccurrenceIdentity(eventIdentifier: identifier, occurrenceDate: item.occurrenceDate)
        return eventStore.events(matching: predicate).first { event in
            guard let eventIdentifier = event.eventIdentifier else { return false }
            return identity.matches(eventIdentifier: eventIdentifier, occurrenceDate: event.occurrenceDate)
        }
    }

    private static func occurrenceIdentifier(for event: EKEvent) -> String {
        guard let identifier = event.eventIdentifier else { return UUID().uuidString }
        return EventOccurrenceIdentity(
            eventIdentifier: identifier,
            occurrenceDate: event.occurrenceDate
        ).stableID
    }

    private static func recurrenceFrequency(from name: String) -> EKRecurrenceFrequency? {
        switch name {
        case "daily": .daily
        case "weekly": .weekly
        case "monthly": .monthly
        case "yearly": .yearly
        default: nil
        }
    }

    private static func recurrenceName(_ frequency: EKRecurrenceFrequency) -> String {
        switch frequency {
        case .daily: "daily"
        case .weekly: "weekly"
        case .monthly: "monthly"
        case .yearly: "yearly"
        @unknown default: "unknown"
        }
    }

    private static func hexString(from cgColor: CGColor) -> String? {
        let color = UIColor(cgColor: cgColor)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return nil }
        return String(format: "%02X%02X%02X", Int(red * 255), Int(green * 255), Int(blue * 255))
    }

    /// Checks for a likely duplicate only inside the event's chosen writable calendar.
    /// This is advisory: the editor always asks the user before proceeding.
    func hasPotentialDuplicate(
        for candidate: AgendaItem,
        excluding existingItem: AgendaItem? = nil
    ) -> Bool {
        guard accessState.canReadEvents,
              let calendarIdentifier = candidate.calendarIdentifier,
              let selectedCalendar = eventStore.calendars(for: .event).first(where: {
                  $0.calendarIdentifier == calendarIdentifier
              }),
              selectedCalendar.allowsContentModifications else {
            return false
        }

        let searchStart: Date
        let searchEnd: Date
        if candidate.isAllDay {
            searchStart = Calendar.current.startOfDay(for: candidate.start)
            searchEnd = Calendar.current.date(byAdding: .day, value: 1, to: searchStart) ?? searchStart.addingTimeInterval(86_400)
        } else {
            searchStart = candidate.start.addingTimeInterval(-5 * 60)
            searchEnd = candidate.start.addingTimeInterval(5 * 60)
        }

        let predicate = eventStore.predicateForEvents(
            withStart: searchStart,
            end: searchEnd,
            calendars: [selectedCalendar]
        )
        return eventStore.events(matching: predicate).contains { event in
            if let existingItem,
               let identifier = existingItem.eventIdentifier,
               event.eventIdentifier == identifier,
               EventOccurrenceIdentity(
                   eventIdentifier: identifier,
                   occurrenceDate: existingItem.occurrenceDate
               ).matches(
                   eventIdentifier: event.eventIdentifier ?? "",
                   occurrenceDate: event.occurrenceDate
               ) {
                return false
            }

            return EventDuplicateMatcher.matches(
                candidateTitle: candidate.title,
                candidateStart: candidate.start,
                candidateIsAllDay: candidate.isAllDay,
                existingTitle: event.title,
                existingStart: event.startDate,
                existingIsAllDay: event.isAllDay
            )
        }
    }

    func fetchEvents(from startDate: Date, to endDate: Date, calendarIdentifiers: Set<String>? = nil) -> [AgendaItem] {
        guard accessState.canReadEvents else { return [] }
        let selectedCalendars: [EKCalendar]?
        if let calendarIdentifiers {
            selectedCalendars = eventStore.calendars(for: .event).filter { calendarIdentifiers.contains($0.calendarIdentifier) }
            if selectedCalendars?.isEmpty == true { return [] }
        } else {
            selectedCalendars = nil
        }

        let predicate = eventStore.predicateForEvents(
            withStart: startDate,
            end: endDate,
            calendars: selectedCalendars
        )

        return eventStore.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }
            .map { event in
                AgendaItem(
                    id: Self.occurrenceIdentifier(for: event),
                    title: event.title?.isEmpty == false ? event.title : "Namnlös händelse",
                    start: event.startDate,
                    end: event.endDate,
                    detail: event.notes,
                    locationTitle: event.location,
                    locationLatitude: event.structuredLocation?.geoLocation?.coordinate.latitude,
                    locationLongitude: event.structuredLocation?.geoLocation?.coordinate.longitude,
                    category: .work,
                    isAllDay: event.isAllDay,
                    calendarColorHex: Self.hexString(from: event.calendar.cgColor),
                    calendarIdentifier: event.calendar.calendarIdentifier,
                    recurrenceFrequency: event.recurrenceRules?.first.map { Self.recurrenceName($0.frequency) },
                    recurrenceInterval: event.recurrenceRules?.first?.interval ?? 1,
                    eventIdentifier: event.eventIdentifier,
                    occurrenceDate: event.occurrenceDate,
                    isDetachedOccurrence: event.isDetached
                )
            }
    }
}
