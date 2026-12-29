import SwiftUI
import EventKit
import PhotosUI
import UIKit

struct AgendaView: View {
    @Environment(TimelineAppState.self) private var appState
    @Environment(\.scenePhase) private var scenePhase
    @State private var items: [AgendaItem] = []
    @State private var showingNewEvent = false
    @State private var showingSearch = false
    @State private var editingItem: AgendaItem?
    @State private var pendingDelete: AgendaItem?
    @State private var saveError: String?
    @State private var reminderItems: [ReminderItem] = []
    @State private var isLoadingReminders = false
    @State private var reminderLoadMessage: String?
    @State private var reminderRefreshRevision = 0
    @State private var dateStripWeekOffset = 0
    @State private var dateStripWeekdayIndex = 0

    private var calendar: Calendar { Calendar.current }

    private var displayedItems: [AgendaItem] {
        appState.isCalendarConnected ? appState.calendarItems : items
    }

    private var agendaStartDate: Date {
        let today = calendar.startOfDay(for: .now)
        let selected = calendar.startOfDay(for: appState.selectedDate)
        return selected < today ? today : selected
    }

    private var visibleDates: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: agendaStartDate) }
    }

    private func normalizeAgendaDate() {
        let today = calendar.startOfDay(for: .now)
        if calendar.startOfDay(for: appState.selectedDate) < today {
            appState.selectedDate = today
        }
    }

    var body: some View {
        GeometryReader { geometry in
            if geometry.size.width >= 700 {
                iPadAgenda
            } else {
                iPhoneAgenda
            }
        }
        .task {
            normalizeAgendaDate()
            appState.refreshCalendarEvents()
            await refreshReminders()
        }
        .onChange(of: appState.selectedDate) { _, newDate in
            let today = calendar.startOfDay(for: .now)
            if calendar.startOfDay(for: newDate) < today {
                appState.selectedDate = today
                return
            }
            appState.refreshCalendarEvents()
            Task { await refreshReminders() }
        }
        .onChange(of: appState.eventStoreRevision) { _, _ in
            // Calendar data is refreshed centrally by TimelineAppState.
            // The agenda only refreshes its separately loaded reminder rows here.
            Task { await refreshReminders() }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await refreshReminders() }
        }
        .sheet(isPresented: $showingSearch) {
            TimelineSearchView { selectedItem in
                editingItem = selectedItem
            }
        }
        .sheet(isPresented: $showingNewEvent) {
            NewAgendaItemSheet(initialDate: appState.selectedDate) { newItem in
                if appState.isCalendarConnected {
                    if !appState.saveCalendarEvent(newItem) {
                        saveError = appState.calendarAccess.lastError ?? "Händelsen kunde inte sparas."
                        return false
                    }
                } else {
                    items.append(newItem)
                }
                return true
            }
        }
        .sheet(item: $editingItem) { item in
            NewAgendaItemSheet(initialDate: item.start, existingItem: item) { updatedItem in
                if appState.isCalendarConnected {
                    if !appState.updateCalendarEvent(updatedItem, originalItem: item) {
                        saveError = appState.calendarAccess.lastError ?? "Händelsen kunde inte uppdateras."
                        return false
                    }
                } else if let index = items.firstIndex(where: { $0.id == item.id }) {
                    items[index] = updatedItem
                }
                return true
            }
        }
        .confirmationDialog(
            (pendingDelete?.isRecurringOccurrence != true ? "Ta bort händelsen?" : "Ta bort detta tillfälle?"),
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(pendingDelete?.isRecurringOccurrence != true ? "Ta bort" : "Ta bort detta tillfälle", role: .destructive) {
                guard let item = pendingDelete else { return }
                if appState.isCalendarConnected {
                    if !appState.deleteCalendarEvent(item) {
                        saveError = appState.calendarAccess.lastError ?? "Händelsen kunde inte tas bort."
                    }
                } else {
                    items.removeAll { $0.id == item.id }
                }
                pendingDelete = nil
            }
            Button("Avbryt", role: .cancel) { pendingDelete = nil }
        } message: {
            Text(pendingDelete.map { item in
                item.isRecurringOccurrence != true
                    ? item.title
                    : "\(item.title)\nEndast det valda tillfället tas bort. Övriga tillfällen i serien behålls."
            } ?? "")
        }
        .alert("Kunde inte spara ändringen", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK") { saveError = nil }
        } message: {
            Text(saveError ?? "")
        }
    }

    private var iPhoneAgenda: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header {
                        withAnimation(.snappy(duration: 0.25)) {
                            appState.selectedDate = .now
                            proxy.scrollTo(calendar.startOfDay(for: .now), anchor: .top)
                        }
                    }
                    dateStrip { date in
                        withAnimation(.snappy(duration: 0.25)) {
                            appState.selectedDate = date
                            proxy.scrollTo(calendar.startOfDay(for: date), anchor: .top)
                        }
                    }
                    .padding(.horizontal, TimelineMetrics.pageHorizontal)

                    calendarConnectionBanner
                        .padding(.horizontal, TimelineMetrics.pageHorizontal)

                    VStack(alignment: .leading, spacing: 25) {
                        ForEach(visibleDates, id: \.self) { date in
                            AgendaDaySection(
                                date: date,
                                items: itemsFor(date),
                                reminders: remindersFor(date),
                                reminderStatusMessage: reminderLoadMessage,
                                isLoadingReminders: isLoadingReminders,
                                isToday: calendar.isDateInToday(date),
                                onSelect: { editingItem = $0 },
                                onDelete: { pendingDelete = $0 },
                                onCompleteReminder: completeReminder
                            )
                            .padding(.horizontal, TimelineMetrics.pageHorizontal)
                            .id(calendar.startOfDay(for: date))
                        }
                    }
                    // Extra scroll range is deliberate: the final row must clear
                    // the system home indicator and the fixed tab bar.
                    .padding(.bottom, 28)
                }
                .padding(.top, 8)
            }
            .scrollIndicators(.hidden)
            .background(TimelineAuroraBackground())
        }
    }

    private func header(onToday: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Text("TIMELINE")
                    .font(.system(size: 19, weight: .semibold, design: .serif))
                    .tracking(4.0)
                    .foregroundStyle(.primary)
                Spacer()
                Button { showingSearch = true } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 18, weight: .regular))
                        .frame(width: 38, height: 38)
                }
                .accessibilityLabel("Sök")
                Button { appState.selectedTab = .reminders } label: {
                    Image(systemName: "bell")
                        .font(.system(size: 18, weight: .regular))
                        .frame(width: 38, height: 38)
                }
                .accessibilityLabel("Påminnelser")
                Button { showingNewEvent = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(TimelineColor.accent)
                        .frame(width: 38, height: 38)
                }
                .accessibilityLabel("Skapa ny händelse")
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, TimelineMetrics.pageHorizontal)

            TimelineSectionCard(tint: TimelineColor.amber, padding: 18) {
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(TimelineColor.amber.opacity(0.13))
                        .frame(width: 132, height: 132)
                        .blur(radius: 28)
                        .offset(x: 28, y: -25)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 7) {
                            Image(systemName: "sparkles")
                                .foregroundStyle(TimelineColor.amber)
                            Text(dayGreeting)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("VECKA \(ISOWeek.number(for: appState.selectedDate))")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(1.3)
                                .foregroundStyle(TimelineColor.amber)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(TimelineColor.amber.opacity(0.12), in: Capsule())
                        }
                        Text(calendarWeekdayName(appState.selectedDate))
                            .font(.system(size: 39, weight: .bold, design: .serif, relativeTo: .largeTitle))
                            .tracking(-1.3)
                            .foregroundStyle(.primary)
                        HStack(alignment: .center) {
                            Text(appState.selectedDate.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "sv_SE"))))
                                .font(.system(size: 23, weight: .regular, design: .serif, relativeTo: .title2))
                                .foregroundStyle(.primary.opacity(0.82))
                            Spacer()
                            Image(systemName: "sunset.fill")
                                .font(.system(size: 23, weight: .medium))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(TimelineColor.amber, TimelineColor.rose)
                                .shadow(color: TimelineColor.amber.opacity(0.30), radius: 9)
                        }
                    }
                }
            }
            .padding(.horizontal, TimelineMetrics.pageHorizontal)
            .overlay(alignment: .topTrailing) {
                if !calendar.isDateInToday(appState.selectedDate) {
                    Button(action: onToday) {
                        Text("Idag")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(TimelineColor.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(TimelineColor.accent.opacity(0.10), in: Capsule())
                    }
                    .padding(.trailing, TimelineMetrics.pageHorizontal + 12)
                    .padding(.top, 12)
                    .accessibilityLabel("Gå till dagens datum")
                }
            }
        }
        .padding(.bottom, 2)
    }

    private var dayGreeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        return switch hour {
        case 5..<11: "God morgon"
        case 11..<17: "God dag"
        case 17..<22: "God kväll"
        default: "Välkommen tillbaka"
        }
    }

    private func calendarWeekdayName(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "sv_SE"))).capitalized
    }

    private func dateStrip(onSelect: @escaping (Date) -> Void) -> some View {
        GeometryReader { geometry in
            let spacing: CGFloat = 7
            let tileWidth = max(0, (geometry.size.width - spacing * 6) / 7)
            TabView(selection: $dateStripWeekOffset) {
                ForEach(-52..<105, id: \.self) { weekOffset in
                    HStack(spacing: spacing) {
                        ForEach(0..<7, id: \.self) { dayOffset in
                            let date = calendar.date(
                                byAdding: .day,
                                value: weekOffset * 7 + dayOffset,
                                to: currentWeekMonday
                            ) ?? .now
                            let selected = calendar.isDate(date, inSameDayAs: appState.selectedDate)
                            Button {
                                dateStripWeekdayIndex = dayOffset
                                onSelect(date)
                            } label: {
                                VStack(spacing: 5) {
                                    Text(calendar.isDateInToday(date) ? "Idag" : date.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "sv_SE"))).capitalized)
                                        .font(.system(size: 12, weight: .semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Text(date.formatted(.dateTime.day().locale(Locale(identifier: "sv_SE"))))
                                        .font(.system(size: 17, weight: .bold, design: .rounded))
                                    Text(ISOWeek.label(for: date))
                                        .font(.system(size: 9, weight: .medium))
                                        .opacity(selected ? 0.9 : 0.65)
                                    HStack(spacing: 3) {
                                        ForEach(Array(calendarDots(for: date).enumerated()), id: \.offset) { _, color in
                                            Circle().fill(color).frame(width: 4, height: 4)
                                        }
                                    }
                                    .frame(height: 4)
                                }
                                .foregroundStyle(selected ? Color.white : Color.primary)
                                .frame(width: tileWidth, height: 76)
                                .background {
                                    RoundedRectangle(cornerRadius: TimelineMetrics.dateTileRadius)
                                        .fill(selected ? TimelineColor.accent : Color.primary.opacity(0.045))
                                }
                                .contentShape(RoundedRectangle(cornerRadius: TimelineMetrics.dateTileRadius))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(date.formatted(date: .complete, time: .omitted)), \(ISOWeek.label(for: date))")
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .tag(weekOffset)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .onAppear {
                dateStripWeekdayIndex = weekdayIndex(for: appState.selectedDate)
                dateStripWeekOffset = weekOffset(for: appState.selectedDate)
            }
            .onChange(of: dateStripWeekOffset) { _, newOffset in
                let date = calendar.date(
                    byAdding: .day,
                    value: newOffset * 7 + dateStripWeekdayIndex,
                    to: currentWeekMonday
                ) ?? .now
                if !calendar.isDate(date, inSameDayAs: appState.selectedDate) {
                    onSelect(date)
                }
            }
            .onChange(of: appState.selectedDate) { _, date in
                let newOffset = weekOffset(for: date)
                dateStripWeekdayIndex = weekdayIndex(for: date)
                if newOffset != dateStripWeekOffset {
                    dateStripWeekOffset = newOffset
                }
            }
        }
        .frame(height: 80)
    }

    private var currentWeekMonday: Date {
        let today = calendar.startOfDay(for: .now)
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        return calendar.date(byAdding: .day, value: -daysSinceMonday, to: today) ?? today
    }

    private func weekdayIndex(for date: Date) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }

    private func weekOffset(for date: Date) -> Int {
        let target = calendar.startOfDay(for: date)
        let days = calendar.dateComponents([.day], from: currentWeekMonday, to: target).day ?? 0
        return min(104, max(-52, days / 7))
    }

    private var iPadAgenda: some View {
        NavigationSplitView {
            List {
                Section("Kalendrar") {
                    if appState.calendarAccess.accessState.canReadEvents {
                        let calendars = appState.calendarAccess.availableCalendars()
                        if calendars.isEmpty {
                            Label("Inga kalendrar tillgängliga", systemImage: "calendar.badge.exclamationmark")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("Det finns inga kalendrar att visa på den här enheten.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(calendars, id: \.calendarIdentifier) { sourceCalendar in
                                Toggle(isOn: Binding(
                                    get: {
                                        appState.visibleCalendarIdentifiers?.contains(sourceCalendar.calendarIdentifier) ?? true
                                    },
                                    set: { isVisible in
                                        appState.setCalendarVisible(sourceCalendar.calendarIdentifier, isVisible: isVisible)
                                    }
                                )) {
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(Color(cgColor: sourceCalendar.cgColor))
                                            .frame(width: 9, height: 9)
                                        Text(sourceCalendar.title)
                                            .lineLimit(1)
                                    }
                                }
                                .tint(TimelineColor.accent)
                            }

                            let visibleCount = calendars.filter { sourceCalendar in
                                appState.visibleCalendarIdentifiers?.contains(sourceCalendar.calendarIdentifier) ?? true
                            }.count
                            if visibleCount == 0 {
                                Text("Alla kalendrar är dolda. Visa minst en för att se händelser.")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Button("Visa alla kalendrar") {
                                    appState.setCalendarsVisible(
                                        calendars.map(\.calendarIdentifier),
                                        isVisible: true
                                    )
                                }
                                .font(.caption.weight(.semibold))
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Apple Kalender är inte tillgänglig", systemImage: "calendar.badge.exclamationmark")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(calendarAccessMessage)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            if appState.calendarAccess.accessState == .notDetermined {
                                Button {
                                    Task { await appState.connectCalendar() }
                                } label: {
                                    if appState.isLoadingCalendar {
                                        ProgressView()
                                    } else {
                                        Text("Anslut Apple Kalender")
                                    }
                                }
                                .disabled(appState.isLoadingCalendar)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("TIMELINE")
            .listStyle(.sidebar)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(spacing: 14) {
                        TimelineBrandMark(size: 48)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(calendar.isDateInToday(appState.selectedDate) ? "Idag och framåt" : "Agenda")
                                .font(.system(.largeTitle, design: .serif, weight: .bold))
                            Text("\(appState.selectedDate.formatted(date: .complete, time: .omitted)) · \(ISOWeek.label(for: appState.selectedDate))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 16)
                        Button {
                            appState.selectedDate = .now
                        } label: {
                            Label("Idag", systemImage: "calendar")
                        }
                        .buttonStyle(.bordered)
                        Button {
                            showingNewEvent = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.headline)
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityLabel("Skapa ny händelse")
                    }

                    TimelineSectionCard(tint: TimelineColor.violet, padding: 8) {
                        dateStrip { appState.selectedDate = $0 }
                    }
                    calendarConnectionBanner
                    if isLoadingReminders || reminderLoadMessage != nil {
                        HStack(alignment: .top, spacing: 8) {
                            if isLoadingReminders {
                                ProgressView()
                            } else {
                                Image(systemName: "info.circle")
                                    .foregroundStyle(TimelineColor.accent)
                            }
                            Text(isLoadingReminders ? "Hämtar påminnelser…" : (reminderLoadMessage ?? ""))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(TimelineColor.card, in: RoundedRectangle(cornerRadius: 14))
                    }

                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 190), spacing: 14, alignment: .top)],
                        alignment: .leading,
                        spacing: 14
                    ) {
                        ForEach(visibleDates, id: \.self) { date in
                            TimelineSectionCard(
                                tint: calendar.isDateInToday(date) ? TimelineColor.accent : TimelineColor.sky,
                                padding: 12
                            ) {
                                VStack(alignment: .leading, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(calendar.isDateInToday(date) ? "Idag" : date.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "sv_SE"))).capitalized)
                                            .font(.headline)
                                        Text("\(date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "sv_SE")))) · \(ISOWeek.label(for: date))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(10)
                                    .background(calendar.isDateInToday(date) ? TimelineColor.accent.opacity(0.14) : Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))

                                    ForEach(itemsFor(date)) { item in
                                        AgendaEventCard(
                                            item: item,
                                            compact: true,
                                            onSelect: { editingItem = item },
                                            onDelete: { pendingDelete = item }
                                        )
                                    }
                                    ForEach(remindersFor(date)) { reminder in
                                        ReminderAgendaCard(item: reminder, compact: true) {
                                            completeReminder(reminder)
                                        }
                                    }
                                    if itemsFor(date).isEmpty && remindersFor(date).isEmpty && !isLoadingReminders && reminderLoadMessage == nil {
                                        Text("Inget planerat")
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
                            }
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: 1440, alignment: .topLeading)
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background { TimelineAuroraBackground() }
        }
        .tint(TimelineColor.accent)
    }

    @ViewBuilder
    private var calendarConnectionBanner: some View {
        if !appState.isCalendarConnected {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "calendar.badge.exclamationmark")
                    .font(.title3)
                    .foregroundStyle(TimelineColor.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Apple Kalender är inte ansluten")
                        .font(.subheadline.weight(.semibold))
                    Text(calendarAccessMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if appState.calendarAccess.accessState == .notDetermined {
                    Button {
                        Task { await appState.connectCalendar() }
                    } label: {
                        if appState.isLoadingCalendar {
                            ProgressView()
                        } else {
                            Text("Anslut")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    .disabled(appState.isLoadingCalendar)
                }
            }
            .padding(13)
            .background(TimelineColor.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, TimelineMetrics.pageHorizontal)
        } else if appState.isLoadingCalendar {
            HStack(spacing: 8) {
                ProgressView()
                Text("Hämtar kalenderhändelser…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, TimelineMetrics.pageHorizontal)
        }
    }

    private var calendarAccessMessage: String {
        appState.calendarAccess.accessState.userFacingMessage
    }


    private func remindersFor(_ date: Date) -> [ReminderItem] {
        guard appState.reminderAccess.accessState.canReadReminders else { return [] }
        let dayStart = calendar.startOfDay(for: date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        let isFirstVisibleDay = calendar.isDate(date, inSameDayAs: visibleDates.first ?? date)
        return reminderItems.filter { item in
            guard let dueDate = item.dueDate else { return false }
            return (dueDate >= dayStart && dueDate < dayEnd) ||
                (isFirstVisibleDay && dueDate < dayStart)
        }.sorted {
            switch ($0.dueDate, $1.dueDate) {
            case let (left?, right?): return left < right
            default: return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
        }
    }

    private func completeReminder(_ item: ReminderItem) {
        guard appState.reminderAccess.completeReminder(item) else {
            saveError = appState.reminderAccess.lastError ?? "Påminnelsen kunde inte slutföras."
            return
        }
        reminderItems.removeAll { $0.id == item.id }
    }

    @MainActor
    private func refreshReminders() async {
        reminderRefreshRevision &+= 1
        let revision = reminderRefreshRevision
        appState.reminderAccess.refreshAuthorizationStatus()
        guard appState.reminderAccess.accessState.canReadReminders else {
            reminderItems = []
            isLoadingReminders = false
            reminderLoadMessage = switch appState.reminderAccess.accessState {
            case .notDetermined:
                "Anslut Apple Påminnelser för att visa dina uppgifter."
            case .writeOnly:
                "Åtkomsten tillåter bara att skapa påminnelser. Läsbehörighet krävs för att visa dem."
            case .denied:
                "Åtkomst till Påminnelser har nekats. Ändra behörigheten i iOS-inställningarna."
            case .restricted:
                "Åtkomst till Påminnelser begränsas av enheten eller dess inställningar."
            case .unknown:
                "Behörigheten till Påminnelser kunde inte fastställas."
            case .fullAccess:
                nil
            }
            return
        }

        isLoadingReminders = true
        reminderLoadMessage = nil
        let fetchedItems = await appState.reminderAccess.fetchIncompleteReminders()
        guard revision == reminderRefreshRevision else { return }
        isLoadingReminders = false
        if let fetchedItems {
            reminderItems = fetchedItems
            reminderLoadMessage = nil
        } else {
            reminderLoadMessage = appState.reminderAccess.lastError
                ?? "Påminnelser kunde inte hämtas. Försök igen."
        }
    }

    private func calendarDots(for date: Date) -> [Color] {
        var seen = Set<String>()
        return itemsFor(date).compactMap { item in
            let key = item.calendarIdentifier ?? item.calendarColorHex ?? item.category.rawValue
            guard seen.insert(key).inserted else { return nil }
            return TimelineColor.event(item)
        }.prefix(4).map { $0 }
    }

    private func itemsFor(_ date: Date) -> [AgendaItem] {
        let interval = CalendarDayInterval(containing: date, calendar: calendar)
        return displayedItems
            .filter { interval.overlaps($0, calendar: calendar) }
            .sorted { $0.start < $1.start }
    }
}

private struct AgendaDaySection: View {
    @Environment(TimelineAppState.self) private var appState
    let date: Date
    let items: [AgendaItem]
    let reminders: [ReminderItem]
    let reminderStatusMessage: String?
    let isLoadingReminders: Bool
    let isToday: Bool
    let onSelect: (AgendaItem) -> Void
    let onDelete: (AgendaItem) -> Void
    let onCompleteReminder: (ReminderItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(isToday ? "Idag" : date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "sv_SE"))).capitalized)
                    .font(.system(size: 23, weight: .bold, design: .serif))
                    .foregroundStyle(.primary)
                Text("· \(date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "sv_SE"))))")
                    .font(.system(size: 15, weight: .regular, design: .serif))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text(ISOWeek.label(for: date))
                    .font(.system(size: 12, weight: .semibold, design: .serif))
                    .foregroundStyle(TimelineColor.accent)
            }
            Rectangle()
                .fill(Color.primary.opacity(0.10))
                .frame(height: 0.7)

            if isLoadingReminders || reminderStatusMessage != nil {
                HStack(alignment: .top, spacing: 8) {
                    if isLoadingReminders {
                        ProgressView()
                    } else {
                        Image(systemName: "info.circle")
                            .foregroundStyle(TimelineColor.accent)
                    }
                    Text(isLoadingReminders ? "Hämtar påminnelser…" : (reminderStatusMessage ?? ""))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }

            ForEach(items) { item in
                AgendaEventCard(item: item, onSelect: { onSelect(item) }, onDelete: { onDelete(item) })
            }
            ForEach(reminders) { reminder in
                ReminderAgendaCard(item: reminder) { onCompleteReminder(reminder) }
            }

            if items.isEmpty && reminders.isEmpty && !isLoadingReminders && reminderStatusMessage == nil {
                Text("Inga händelser eller uppgifter")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            }
        }
    }
}

private struct ReminderAgendaCard: View {
    let item: ReminderItem
    var compact = false
    let onComplete: () -> Void

    private var isOverdue: Bool {
        ReminderDueDateGroup.classify(
            dueDate: item.dueDate,
            hasTime: item.hasTime,
            now: .now,
            calendar: .current
        ) == .overdue
    }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onComplete) {
                Image(systemName: "circle")
                    .font(.system(size: compact ? 16 : 18, weight: .medium))
                    .foregroundStyle(isOverdue ? .red : TimelineColor.accent)
                    .frame(width: 25)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Markera \(item.title) som klar")
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: compact ? 12 : 14, weight: .semibold))
                    .lineLimit(2)
                HStack(spacing: 5) {
                    Text(isOverdue ? "Försenad" : "Påminnelse")
                    Text("·")
                    Text(item.listTitle)
                    if item.priority == 1 { Text("· Hög prioritet").foregroundStyle(TimelineColor.accent) }
                }
                .font(.caption2)
                .foregroundStyle(isOverdue ? .red : .secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, compact ? 8 : 11)
        .background(TimelineColor.card, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(isOverdue ? Color.red : TimelineColor.accent)
                .frame(width: 4)
                .padding(.vertical, 8)
        }
    }
}

private struct AgendaEventCard: View {
    @Environment(TimelineAppState.self) private var appState
    let item: AgendaItem
    var compact = false
    let onSelect: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(TimelineColor.event(item))
                    .frame(width: 4)
                HStack(alignment: .center, spacing: 12) {
                    Text(item.isAllDay ? "Heldag" : item.start.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: compact ? 11 : 13, weight: .semibold, relativeTo: .caption))
                        .monospacedDigit()
                        .foregroundStyle(.primary.opacity(0.82))
                        .frame(minWidth: compact ? 42 : 52, alignment: .leading)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.system(size: compact ? 13 : 16, weight: .semibold, relativeTo: .headline))
                            .lineLimit(2)
                            .foregroundStyle(.primary)
                        if let place = item.locationTitle {
                            Label(place, systemImage: "mappin")
                                .font(.system(size: 12, relativeTo: .caption))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        } else if let end = item.end {
                            Text("\(item.start.formatted(date: .omitted, time: .shortened)) – \(end.formatted(date: .omitted, time: .shortened))")
                                .font(.system(size: 12, relativeTo: .caption))
                                .foregroundStyle(.secondary)
                        }
                        if let note = item.detail, !note.isEmpty {
                            Text(note)
                                .font(.system(size: 12, relativeTo: .caption))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        if let calendarName = appState.calendarAccess.calendarTitle(for: item.calendarIdentifier) {
                            HStack(spacing: 5) {
                                Circle().fill(TimelineColor.event(item)).frame(width: 6, height: 6)
                                Text(calendarName).font(.system(size: 10, weight: .medium, relativeTo: .caption2)).lineLimit(1)
                            }
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                            .accessibilityLabel("Kalender: \(calendarName)")
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, compact ? 9 : 12)
            }
            .background(TimelineColor.card, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(TimelineColor.event(item).opacity(0.12), lineWidth: 0.8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Öppnar händelsen. Håll in för fler åtgärder.")
        .contextMenu {
            Button("Redigera", systemImage: "pencil", action: onSelect)
            Button("Ta bort", systemImage: "trash", role: .destructive, action: onDelete)
        }
    }
}

private struct NewAgendaItemSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(TimelineAppState.self) private var appState
    let initialDate: Date
    let existingItem: AgendaItem?
    let onSave: (AgendaItem) -> Bool

    @State private var title = ""
    @State private var quickEntry = ""
    @State private var detail = ""
    @State private var locationTitle = ""
    @State private var locationLatitude: Double?
    @State private var locationLongitude: Double?
    @State private var date: Date
    @State private var startTime: Date
    @State private var endTime: Date
    @State private var isAllDay = false
    @State private var recurrenceFrequency = "none"
    @State private var recurrenceInterval = 1
    @State private var selectedCalendarIdentifier = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var imageRecognitionRequestID: UUID?
    @State private var isRecognizingImageText = false
    @State private var imageCaptureError: String?
    @State private var pendingImageDrafts: [NaturalLanguageEventDraft] = []
    @State private var pendingSaveItem: AgendaItem?
    @State private var showingDuplicateWarning = false

    private var recurrenceUnit: String {
        switch recurrenceFrequency {
        case "daily": return recurrenceInterval == 1 ? "dag" : "dagar"
        case "weekly": return recurrenceInterval == 1 ? "vecka" : "veckor"
        case "monthly": return recurrenceInterval == 1 ? "månad" : "månader"
        case "yearly": return recurrenceInterval == 1 ? "år" : "år"
        default: return "intervall"
        }
    }

    private var writableCalendars: [EKCalendar] {
        appState.calendarAccess.availableCalendars()
            .filter(\.allowsContentModifications)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    private var resolvedTimeRange: AgendaEventTimeRange? {
        let calendar = Calendar.current
        if isAllDay {
            return AgendaEventTimeRange.allDay(on: date, calendar: calendar)
        }
        return AgendaEventTimeRange.make(
            date: date,
            startTime: startTime,
            endTime: endTime,
            calendar: calendar
        )
    }

    private var hasValidTimeRange: Bool {
        resolvedTimeRange != nil
    }

    init(initialDate: Date, existingItem: AgendaItem? = nil, onSave: @escaping (AgendaItem) -> Bool) {
        self.initialDate = initialDate
        self.existingItem = existingItem
        self.onSave = onSave
        _title = State(initialValue: existingItem?.title ?? "")
        _detail = State(initialValue: existingItem?.detail ?? "")
        _locationTitle = State(initialValue: existingItem?.locationTitle ?? "")
        _locationLatitude = State(initialValue: existingItem?.locationLatitude)
        _locationLongitude = State(initialValue: existingItem?.locationLongitude)
        _date = State(initialValue: existingItem?.start ?? initialDate)
        _startTime = State(initialValue: existingItem?.start ?? Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: initialDate) ?? initialDate)
        _endTime = State(initialValue: existingItem?.end ?? Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: initialDate) ?? initialDate)
        _isAllDay = State(initialValue: existingItem?.isAllDay ?? false)
        _recurrenceFrequency = State(initialValue: existingItem?.recurrenceFrequency ?? "none")
        _recurrenceInterval = State(initialValue: existingItem?.recurrenceInterval ?? 1)
    }

    private func applyDraftToEditor(_ draft: NaturalLanguageEventDraft) {
        title = draft.title
        date = draft.start
        startTime = draft.start
        endTime = draft.end
        isAllDay = false

        // Each OCR draft is a separate event. Never carry manually edited or
        // OCR-derived supporting details from the previously reviewed draft.
        detail = ""
        locationTitle = ""
        locationLatitude = nil
        locationLongitude = nil
    }

    private func applyNaturalLanguageEntry() {
        let sourceText = quickEntry
        let parser = NaturalLanguageEventParser()
        let drafts = parser.parseMultiple(sourceText)
        guard let first = drafts.first else {
            imageCaptureError = "Kunde inte hitta en tydlig händelse med datum och tid. Kontrollera texten och komplettera manuellt."
            return
        }
        pendingImageDrafts = drafts
        applyDraftToEditor(first)

        // Supporting OCR details are attached only when the image resolves to
        // one event. With multiple events, a shared address/note could belong
        // to any one of them, so leave those fields for manual review.
        if drafts.count == 1 {
            let supplementary = OCRSupplementaryDetails.extract(from: sourceText)
            if locationTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let location = supplementary.location {
                locationTitle = location
                locationLatitude = nil
                locationLongitude = nil
            }
            if detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let notes = supplementary.notes {
                detail = notes
            }
        }
        imageCaptureError = nil
        quickEntry = ""
    }

    private func advanceImageDraftQueue() {
        guard !pendingImageDrafts.isEmpty else { dismiss(); return }
        pendingImageDrafts.removeFirst()
        if let next = pendingImageDrafts.first {
            applyDraftToEditor(next)
        } else {
            dismiss()
        }
    }

    private func attemptSave() {
        guard let timeRange = resolvedTimeRange else { return }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let item = AgendaItem(
            id: existingItem?.id ?? UUID().uuidString,
            title: trimmedTitle,
            start: timeRange.start,
            end: timeRange.end,
            detail: detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : detail.trimmingCharacters(in: .whitespacesAndNewlines),
            locationTitle: locationTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : locationTitle.trimmingCharacters(in: .whitespacesAndNewlines),
            locationLatitude: locationLatitude,
            locationLongitude: locationLongitude,
            category: existingItem?.category ?? .work,
            isAllDay: isAllDay,
            calendarColorHex: existingItem?.calendarColorHex,
            calendarIdentifier: selectedCalendarIdentifier.isEmpty ? existingItem?.calendarIdentifier : selectedCalendarIdentifier,
            recurrenceFrequency: existingItem == nil && recurrenceFrequency != "none" ? recurrenceFrequency : nil,
            recurrenceInterval: recurrenceFrequency == "none" ? 1 : recurrenceInterval,
            eventIdentifier: existingItem?.eventIdentifier,
            occurrenceDate: existingItem?.occurrenceDate,
            isDetachedOccurrence: existingItem?.isDetachedOccurrence ?? false
        )

        if appState.isCalendarConnected,
           appState.calendarAccess.hasPotentialDuplicate(for: item, excluding: existingItem) {
            pendingSaveItem = item
            showingDuplicateWarning = true
            return
        }
        commitSave(item)
    }

    private func commitSave(_ item: AgendaItem) {
        if onSave(item) {
            if !pendingImageDrafts.isEmpty {
                advanceImageDraftQueue()
            } else {
                dismiss()
            }
        }
        pendingSaveItem = nil
    }

    private func recognizeCapturedImage(_ image: UIImage) {
        let requestID = UUID()
        imageRecognitionRequestID = requestID
        isRecognizingImageText = true
        imageCaptureError = nil

        Task {
            defer {
                if imageRecognitionRequestID == requestID {
                    isRecognizingImageText = false
                    imageRecognitionRequestID = nil
                }
            }
            do {
                let recognizedText = try await ImageTextRecognizer.recognize(in: image)
                guard imageRecognitionRequestID == requestID else { return }
                quickEntry = recognizedText
            } catch {
                guard imageRecognitionRequestID == requestID else { return }
                imageCaptureError = error.localizedDescription
            }
        }
    }


    var body: some View {
        NavigationStack {
            Form {
                Section("Snabbregistrering") {
                    PhotosPicker(selection: $selectedPhoto, matching: .images, photoLibrary: .shared()) {
                        Label("Välj bild", systemImage: "photo")
                    }
                    .disabled(isRecognizingImageText)

                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            showingCamera = true
                        } label: {
                            Label("Ta foto", systemImage: "camera")
                        }
                        .disabled(isRecognizingImageText)
                    }
                    if isRecognizingImageText {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Läser text lokalt på enheten…")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let imageCaptureError {
                        Text(imageCaptureError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                    TextField("T.ex. Fika med Sara imorgon 16:00", text: $quickEntry, axis: .vertical)
                        .lineLimit(2...6)
                        .textInputAutocapitalization(.sentences)
                        .submitLabel(.done)
                        .onSubmit(applyNaturalLanguageEntry)
                    Button {
                        applyNaturalLanguageEntry()
                    } label: {
                        Label("Tolka datum och tid", systemImage: "sparkles")
                    }
                    .disabled(quickEntry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if !pendingImageDrafts.isEmpty {
                    Section("Händelser från bilden · \(pendingImageDrafts.count) kvar") {
                        ForEach(Array(pendingImageDrafts.enumerated()), id: \.offset) { index, draft in
                            Button {
                                if index > 0 {
                                    pendingImageDrafts.remove(at: index)
                                    pendingImageDrafts.insert(draft, at: 0)
                                }
                                applyDraftToEditor(draft)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(draft.title).font(.subheadline.weight(.semibold))
                                    Text("\(draft.start.formatted(date: .complete, time: .shortened)) · \(ISOWeek.label(for: draft.start)) · \(ISOWeek.weekYear(for: draft.start))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                        Text("Granska varje händelse och tryck Lägg till. Nästa händelse öppnas därefter automatiskt.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section("Händelse") {
                    TextField("Titel", text: $title)
                    TimelinePlacePickerField(text: $locationTitle, latitude: $locationLatitude, longitude: $locationLongitude)
                    TextField("Anteckningar", text: $detail, axis: .vertical)
                        .lineLimit(2...5)
                    DatePicker("Datum", selection: $date, displayedComponents: .date)
                    HStack {
                        Text("Vecka")
                        Spacer()
                        Text("\(ISOWeek.label(for: date)) · \(ISOWeek.weekYear(for: date))")
                            .foregroundStyle(.secondary)
                    }
                    Toggle("Heldag", isOn: $isAllDay)
                    if !isAllDay {
                        DatePicker("Börjar", selection: $startTime, displayedComponents: .hourAndMinute)
                        DatePicker("Slutar", selection: $endTime, displayedComponents: .hourAndMinute)
                    }
                }
                Section("Kalender") {
                    if appState.isCalendarConnected && !writableCalendars.isEmpty {
                        Picker("Spara i", selection: $selectedCalendarIdentifier) {
                            ForEach(writableCalendars, id: \.calendarIdentifier) { sourceCalendar in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(Color(cgColor: sourceCalendar.cgColor))
                                        .frame(width: 9, height: 9)
                                    Text(sourceCalendar.title)
                                }
                                .tag(sourceCalendar.calendarIdentifier)
                            }
                        }
                    } else if appState.isCalendarConnected {
                        Text("Ingen skrivbar kalender är tillgänglig.")
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Anslut Apple Kalender för att välja kalender.")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Upprepning") {
                    if existingItem?.isRecurringOccurrence == true {
                        Label(existingItem?.isDetachedOccurrence == true ? "Detta tillfälle har flyttats från sin ursprungliga tid. Ändringar gäller bara detta tillfälle." : "Detta är ett återkommande tillfälle. Dina ändringar gäller bara detta tillfälle. Övriga tillfällen i serien lämnas oförändrade.", systemImage: "repeat")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else if existingItem == nil {
                        Picker("Upprepa", selection: $recurrenceFrequency) {
                            Text("Aldrig").tag("none")
                            Text("Varje dag").tag("daily")
                            Text("Varje vecka").tag("weekly")
                            Text("Varje månad").tag("monthly")
                            Text("Varje år").tag("yearly")
                        }
                        if recurrenceFrequency != "none" {
                            Stepper("Intervall: var \(recurrenceInterval) \(recurrenceUnit)", value: $recurrenceInterval, in: 1...30)
                                .accessibilityHint("Välj hur ofta händelsen ska upprepas, från 1 till 30 intervall.")
                        }
                    } else {
                        Text("Händelsen ingår inte i en återkommande serie.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background { TimelineAuroraBackground() }
            .navigationTitle(existingItem == nil ? "Ny händelse" : (existingItem?.isRecurringOccurrence != true ? "Redigera händelse" : "Redigera tillfälle"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(existingItem == nil ? "Lägg till" : "Spara") {
                        attemptSave()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !hasValidTimeRange)
                }
            }
        }
        .sheet(isPresented: $showingCamera) {
            CameraCaptureView { image in
                showingCamera = false
                guard let image else { return }
                recognizeCapturedImage(image)
            }
            .ignoresSafeArea()
        }
        .task(id: selectedPhoto) {
            guard let selectedPhoto else { return }
            let requestID = UUID()
            imageRecognitionRequestID = requestID
            isRecognizingImageText = true
            imageCaptureError = nil
            defer {
                // A cancelled older task must not clear the state of a newer
                // Photos selection while Vision is still finishing its request.
                if imageRecognitionRequestID == requestID {
                    isRecognizingImageText = false
                    imageRecognitionRequestID = nil
                    self.selectedPhoto = nil
                }
            }
            do {
                guard let data = try await selectedPhoto.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else {
                    throw ImageTextRecognitionError.noImage
                }
                try Task.checkCancellation()
                let recognizedText = try await ImageTextRecognizer.recognize(in: image)
                try Task.checkCancellation()
                guard imageRecognitionRequestID == requestID else { return }
                quickEntry = recognizedText
            } catch is CancellationError {
                // Selection changed or the editor was dismissed.
            } catch {
                guard imageRecognitionRequestID == requestID else { return }
                imageCaptureError = error.localizedDescription
            }
        }
        .onAppear {
            if selectedCalendarIdentifier.isEmpty {
                selectedCalendarIdentifier = existingItem?.calendarIdentifier
                    ?? appState.calendarAccess.defaultCalendarIdentifier
                    ?? writableCalendars.first?.calendarIdentifier
                    ?? ""
            }
        }
        .confirmationDialog(
            "Liknande händelse finns redan",
            isPresented: $showingDuplicateWarning,
            titleVisibility: .visible
        ) {
            Button("Spara ändå") {
                if let pendingSaveItem {
                    commitSave(pendingSaveItem)
                }
            }
            Button("Avbryt", role: .cancel) {
                pendingSaveItem = nil
            }
        } message: {
            Text("Det finns redan en händelse med samma rubrik och ungefär samma tid i den valda kalendern.")
        }
        .presentationDetents([.medium, .large])
    }
}
