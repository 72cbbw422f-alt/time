import SwiftUI
import EventKit

struct MoreSettingsView: View {
    @Environment(TimelineAppState.self) private var appState
    @State private var calendars: [EKCalendar] = []
    @State private var isConnecting = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Utseende") {
                    Picker("Tema", selection: Binding(
                        get: { appState.appearance },
                        set: { appState.setAppearance($0) }
                    )) {
                        Text("Följ systemet").tag(TimelineAppearance.system)
                        Text("Ljust").tag(TimelineAppearance.light)
                        Text("Mörkt").tag(TimelineAppearance.dark)
                    }
                }

                Section {
                    if appState.calendarAccess.accessState.canReadEvents {
                        if calendars.isEmpty {
                            Text("Inga kalendrar hittades.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(calendars, id: \.calendarIdentifier) { calendar in
                                Toggle(isOn: visibilityBinding(for: calendar)) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(calendar.title)
                                        Text(calendar.source.title)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(calendarAccessMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if appState.calendarAccess.accessState == .notDetermined {
                                Button {
                                    Task { await connectCalendar() }
                                } label: {
                                    if isConnecting { ProgressView() } else { Text("Anslut Apple Kalender") }
                                }
                                .disabled(isConnecting)
                            }
                        }
                    }
                } header: {
                    Text("Kalendrar")
                } footer: {
                    Text("Dölj kalendrar som du inte vill se i agendan och kalenderns vyer. Händelserna finns kvar i Apple Kalender.")
                }

                Section("Om TIMELINE") {
                    LabeledContent("Version", value: "Förhandsversion")
                    LabeledContent("Kalenderdata", value: "Apple Kalender")
                    LabeledContent("Påminnelser", value: "Apple Påminnelser")
                }
            }
            .navigationTitle("Mer")
        }
        .task { loadCalendars() }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            loadCalendars()
        }
    }

    private var calendarAccessMessage: String {
        switch appState.calendarAccess.accessState {
        case .notDetermined:
            "Anslut Apple Kalender för att välja vilka kalendrar som visas."
        case .writeOnly:
            "Läsbehörighet krävs för att visa och filtrera kalendrar."
        case .denied:
            "Kalenderåtkomst nekad. Ändra behörigheten i iOS-inställningarna."
        case .restricted:
            "Kalenderåtkomst är begränsad på enheten."
        case .unknown:
            "Kalenderbehörigheten kunde inte fastställas."
        case .fullAccess:
            ""
        }
    }

    private func visibilityBinding(for calendar: EKCalendar) -> Binding<Bool> {
        Binding(
            get: { !appState.hiddenCalendarIdentifiers.contains(calendar.calendarIdentifier) },
            set: { appState.setCalendarVisible(calendar.calendarIdentifier, isVisible: $0) }
        )
    }

    private func loadCalendars() {
        appState.calendarAccess.refreshAuthorizationStatus()
        calendars = appState.calendarAccess.availableCalendars()
    }

    @MainActor
    private func connectCalendar() async {
        isConnecting = true
        _ = await appState.calendarAccess.requestFullAccess()
        loadCalendars()
        appState.refreshCalendarEvents()
        isConnecting = false
    }
}
