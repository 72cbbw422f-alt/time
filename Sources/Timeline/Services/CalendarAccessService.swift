import EventKit
import Foundation
import Observation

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

    func availableCalendars() -> [EKCalendar] {
        guard accessState.canReadEvents else { return [] }
        return eventStore.calendars(for: .event)
    }

    func fetchEvents(from startDate: Date, to endDate: Date) -> [AgendaItem] {
        guard accessState.canReadEvents else { return [] }

        let predicate = eventStore.predicateForEvents(
            withStart: startDate,
            end: endDate,
            calendars: nil
        )

        return eventStore.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }
            .map { event in
                AgendaItem(
                    id: event.eventIdentifier ?? UUID().uuidString,
                    title: event.title?.isEmpty == false ? event.title : "Namnlös händelse",
                    start: event.startDate,
                    end: event.endDate,
                    detail: event.location,
                    category: .work,
                    isAllDay: event.isAllDay
                )
            }
    }
}
