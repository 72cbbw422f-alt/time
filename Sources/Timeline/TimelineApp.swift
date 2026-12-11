import SwiftUI
import Observation

@main
struct TimelineApp: App {
    @State private var appState = TimelineAppState()

    var body: some Scene {
        WindowGroup {
            TimelineRootView()
                .environment(appState)
                .preferredColorScheme(appState.appearance.colorScheme)
        }
    }
}

@MainActor
@Observable
final class TimelineAppState {
    var appearance: TimelineAppearance = .system
    var selectedTab: TimelineTab = .today
    var selectedDate: Date = .now
    let calendarAccess = CalendarAccessService()
    private(set) var calendarItems: [AgendaItem] = []
    private(set) var isLoadingCalendar = false

    var isCalendarConnected: Bool {
        calendarAccess.accessState.canReadEvents
    }

    func refreshCalendarEvents() {
        calendarAccess.refreshAuthorizationStatus()
        guard isCalendarConnected else {
            calendarItems = []
            return
        }

        let calendar = Calendar.current
        let start = calendar.startOfDay(for: selectedDate)
        let end = calendar.date(byAdding: .day, value: 15, to: start) ?? start
        isLoadingCalendar = true
        calendarItems = calendarAccess.fetchEvents(from: start, to: end)
        isLoadingCalendar = false
    }

    @discardableResult
    func saveCalendarEvent(_ item: AgendaItem) -> Bool {
        guard calendarAccess.createEvent(item) else { return false }
        selectedDate = item.start
        refreshCalendarEvents()
        return true
    }

    @discardableResult
    func updateCalendarEvent(_ item: AgendaItem) -> Bool {
        guard calendarAccess.updateEvent(item) else { return false }
        selectedDate = item.start
        refreshCalendarEvents()
        return true
    }

    @discardableResult
    func deleteCalendarEvent(id: String) -> Bool {
        guard calendarAccess.deleteEvent(withIdentifier: id) else { return false }
        refreshCalendarEvents()
        return true
    }

    func connectCalendar() async {
        isLoadingCalendar = true
        let granted = await calendarAccess.requestFullAccess()
        if granted {
            refreshCalendarEvents()
        }
        isLoadingCalendar = false
    }
}

enum TimelineAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum TimelineTab: String, CaseIterable, Identifiable {
    case today = "Idag"
    case calendar = "Kalender"
    case tasks = "Uppgifter"
    case reminders = "Påminnelser"
    case more = "Mer"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .today: "calendar.day.timeline.left"
        case .calendar: "calendar"
        case .tasks: "checkmark.circle"
        case .reminders: "bell"
        case .more: "line.3.horizontal"
        }
    }
}

struct TimelineRootView: View {
    @Environment(TimelineAppState.self) private var appState

    var body: some View {
        TabView(selection: Binding(
            get: { appState.selectedTab },
            set: { appState.selectedTab = $0 }
        )) {
            AgendaView()
                .tabItem { Label("Idag", systemImage: TimelineTab.today.symbol) }
                .tag(TimelineTab.today)

            PlaceholderSectionView(title: "Kalender", subtitle: "Dag, vecka, månad och år.")
                .tabItem { Label("Kalender", systemImage: TimelineTab.calendar.symbol) }
                .tag(TimelineTab.calendar)

            PlaceholderSectionView(title: "Uppgifter", subtitle: "Din planering samlad på ett ställe.")
                .tabItem { Label("Uppgifter", systemImage: TimelineTab.tasks.symbol) }
                .tag(TimelineTab.tasks)

            PlaceholderSectionView(title: "Påminnelser", subtitle: "Påminnelser från Apple Reminders.")
                .tabItem { Label("Påminnelser", systemImage: TimelineTab.reminders.symbol) }
                .tag(TimelineTab.reminders)

            PlaceholderSectionView(title: "Mer", subtitle: "Inställningar och kalenderhantering.")
                .tabItem { Label("Mer", systemImage: TimelineTab.more.symbol) }
                .tag(TimelineTab.more)
        }
        .tint(TimelineColor.accent)
    }
}

struct PlaceholderSectionView: View {
    let title: String
    let subtitle: String

    var body: some View {
        NavigationStack {
            ContentUnavailableView(title, systemImage: "calendar", description: Text(subtitle))
                .navigationTitle(title)
        }
    }
}
