import SwiftUI
import EventKit

private enum CalendarDisplayMode: String, CaseIterable, Identifiable, Hashable {
    case day = "Dag"
    case week = "Vecka"
    case month = "Månad"
    case year = "År"

    var id: String { rawValue }
}

struct CalendarOverviewView: View {
    @Environment(TimelineAppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var selectedDate: Date { appState.selectedDate }
    @State private var mode: CalendarDisplayMode = .month
    @State private var events: [AgendaItem] = []
    @State private var refreshTask: Task<Void, Never>?

    private var calendar: Calendar { ISOWeek.calendar }

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                NavigationSplitView {
                    calendarSidebar
                        .navigationTitle("TIMELINE")
                        .navigationSplitViewColumnWidth(min: 210, ideal: 245, max: 285)
                } detail: {
                    NavigationStack {
                        calendarContent
                    }
                }
            } else {
                NavigationStack {
                    calendarContent
                }
            }
        }
        .task { scheduleEventRefresh() }
        .onChange(of: selectedDate) { _, _ in scheduleEventRefresh() }
        .onChange(of: mode) { _, _ in scheduleEventRefresh() }
        .onChange(of: appState.calendarDataRevision) { _, _ in
            scheduleEventRefresh()
        }
        .onDisappear {
            refreshTask?.cancel()
            refreshTask = nil
        }
    }

    private var calendarSidebar: some View {
        List {
            Section("Kalendervy") {
                calendarModeButton(.day, title: "Dag", symbol: "calendar.day.timeline.left")
                calendarModeButton(.week, title: "Vecka", symbol: "calendar.badge.clock")
                calendarModeButton(.month, title: "Månad", symbol: "calendar")
                calendarModeButton(.year, title: "År", symbol: "calendar")
            }

            Section("Valt datum") {
                VStack(alignment: .leading, spacing: 5) {
                    Text(selectedDate.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(Locale(identifier: "sv_SE"))).capitalized)
                        .font(.subheadline.weight(.semibold))
                    Text(ISOWeek.label(for: selectedDate))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(TimelineColor.accent)
                    Text(periodTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                Button {
                    appState.selectedDate = .now
                } label: {
                    Label("Gå till idag", systemImage: "sun.max")
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func calendarModeButton(_ selection: CalendarDisplayMode, title: String, symbol: String) -> some View {
        Button {
            mode = selection
        } label: {
            Label(title, systemImage: symbol)
                .foregroundStyle(mode == selection ? TimelineColor.accent : Color.primary)
                .contentShape(Rectangle())
        }
        .listRowBackground(mode == selection ? TimelineColor.accent.opacity(0.12) : Color.clear)
        .accessibilityValue(mode == selection ? "Vald" : "")
        .accessibilityAddTraits(mode == selection ? .isSelected : [])
        .buttonStyle(.plain)
    }

    private var calendarContent: some View {
        VStack(spacing: 14) {
            if horizontalSizeClass != .regular {
                Picker("Vy", selection: $mode) {
                    ForEach(CalendarDisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
            }

            HStack {
                Button {
                    moveDate(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                }
                .accessibilityLabel("Föregående period")
                Spacer()
                Text(periodTitle)
                    .font(.headline)
                Spacer()
                Button {
                    moveDate(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                }
                .accessibilityLabel("Nästa period")
            }
            .padding(.horizontal)

            Group {
                switch mode {
                case .day: dayView
                case .week: weekView
                case .month: monthView
                case .year: yearView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.top, 10)
        .navigationTitle("Kalender")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Idag") {
                    appState.selectedDate = .now
                }
            }
        }
    }

    private var periodTitle: String {
        switch mode {
        case .day:
            "\(selectedDate.formatted(date: .complete, time: .omitted)) · \(ISOWeek.label(for: selectedDate))"
        case .week:
            "v. \(ISOWeek.number(for: selectedDate)) · \(ISOWeek.weekYear(for: selectedDate))"
        case .month:
            selectedDate.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "sv_SE"))).capitalized
        case .year:
            String(calendar.component(.year, from: selectedDate))
        }
    }

    private var dayView: some View {
        let dayEvents = eventsFor(selectedDate)
        return List {
            if dayEvents.isEmpty {
                ContentUnavailableView("Inga händelser", systemImage: "calendar", description: Text("Den här dagen är fri i dina anslutna kalendrar."))
            } else {
                ForEach(dayEvents) { event in
                    calendarEventRow(event)
                }
            }
        }
        .listStyle(.plain)
    }

    private var weekView: some View {
        let dates = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: ISOWeek.startDate(containing: selectedDate)) }
        return ViewThatFits(in: .horizontal) {
            ipadWeekGrid(dates)
                .frame(minWidth: 760)
            compactWeekList(dates)
        }
    }

    private func ipadWeekGrid(_ dates: [Date]) -> some View {
        let columns = Array(repeating: GridItem(.flexible(minimum: 96), spacing: 10, alignment: .top), count: 7)
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(ISOWeek.label(for: selectedDate))
                        .font(.headline.weight(.semibold))
                    Text(ISOWeek.weekRangeLabel(for: selectedDate))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                LazyVGrid(columns: columns, alignment: .center, spacing: 10) {
                    ForEach(dates, id: \.self) { date in
                        Button {
                            appState.selectedDate = date
                            mode = .day
                        } label: {
                            VStack(alignment: .leading, spacing: 9) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "sv_SE"))).capitalized)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Text(date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "sv_SE"))))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(ISOWeek.label(for: date))
                                        .font(.system(.caption2, design: .rounded, weight: .semibold))
                                        .foregroundStyle(TimelineColor.accent)
                                }
                                Rectangle()
                                    .fill(Color.primary.opacity(0.08))
                                    .frame(height: 1)
                                let dayEvents = eventsFor(date)
                                if dayEvents.isEmpty {
                                    Text("Inga händelser")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                } else {
                                    ForEach(dayEvents) { event in
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(event.isAllDay ? "Heldag" : event.start.formatted(date: .omitted, time: .shortened))
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundStyle(.secondary)
                                            Text(event.title)
                                                .font(.caption.weight(.medium))
                                                .lineLimit(3)
                                                .multilineTextAlignment(.leading)
                                                .foregroundStyle(.primary)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(7)
                                        .background(TimelineColor.event(event).opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                                        .overlay(alignment: .leading) {
                                            RoundedRectangle(cornerRadius: 2)
                                                .fill(TimelineColor.event(event))
                                                .frame(width: 3)
                                        }
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, minHeight: 230, alignment: .topLeading)
                            .padding(9)
                            .background(Color.primary.opacity(calendar.isDateInToday(date) ? 0.075 : 0.035), in: RoundedRectangle(cornerRadius: 12))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(calendar.isDateInToday(date) ? TimelineColor.accent.opacity(0.65) : Color.primary.opacity(0.07), lineWidth: 1)
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(date.formatted(date: .complete, time: .omitted)), \(ISOWeek.label(for: date)), \(eventsFor(date).count) händelser")
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 20)
        }
    }

    private func compactWeekList(_ dates: [Date]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(ISOWeek.weekRangeLabel(for: selectedDate))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(dates, id: \.self) { date in
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated).locale(Locale(identifier: "sv_SE"))).capitalized)
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(ISOWeek.label(for: date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        let dayEvents = eventsFor(date)
                        if dayEvents.isEmpty {
                            Text("Inga händelser")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        } else {
                            ForEach(dayEvents) { event in calendarEventRow(event) }
                        }
                    }
                    .padding(12)
                    .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
                    .contentShape(Rectangle())
                    .onTapGesture { appState.selectedDate = date; mode = .day }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
    }

    private var monthView: some View {
        let dates = monthGridDates
        let weeks = stride(from: 0, to: dates.count, by: 7).map { offset in
            Array(dates[offset..<min(offset + 7, dates.count)])
        }
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 7)
        return ScrollView {
            VStack(spacing: 7) {
                HStack(spacing: 4) {
                    Text("v.")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22)
                    ForEach(Array(["Må", "Ti", "On", "To", "Fr", "Lö", "Sö"].enumerated()), id: \.offset) { entry in
                        Text(entry.element)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                ForEach(Array(weeks.enumerated()), id: \.offset) { entry in
                    let week = entry.element
                    HStack(alignment: .top, spacing: 4) {
                        if let firstDay = week.first {
                            Text(String(ISOWeek.number(for: firstDay)))
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .frame(width: 22)
                                .padding(.top, 5)
                        }
                        HStack(alignment: .top, spacing: 4) {
                            ForEach(week, id: \.self) { date in
                                monthDayCell(date)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 20)
        }
    }

    private func monthDayCell(_ date: Date) -> some View {
        let inMonth = calendar.isDate(date, equalTo: selectedDate, toGranularity: .month)
        let selected = calendar.isDate(date, inSameDayAs: selectedDate)
        let today = calendar.isDateInToday(date)
        let dayEvents = eventsFor(date)
        return Button {
            appState.selectedDate = date
            mode = .day
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(date.formatted(.dateTime.day()))
                    .font(.system(size: 14, weight: selected || today ? .bold : .medium))
                    .foregroundStyle(selected ? Color.white : (inMonth ? Color.primary : Color.secondary.opacity(0.35)))
                    .frame(maxWidth: .infinity)
                    .frame(height: 20)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 7).fill(TimelineColor.accent)
                        } else if today {
                            RoundedRectangle(cornerRadius: 7).stroke(TimelineColor.accent, lineWidth: 1.2)
                        }
                    }
                ForEach(Array(dayEvents.prefix(2))) { event in
                    HStack(spacing: 3) {
                        Circle()
                            .fill(TimelineColor.event(event))
                            .frame(width: 4, height: 4)
                        Text(event.title)
                            .font(.system(size: 9, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .foregroundStyle(inMonth ? Color.primary : Color.secondary.opacity(0.4))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                if dayEvents.count > 2 {
                    Text("+\(dayEvents.count - 2)")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(4)
            .frame(maxWidth: .infinity, minHeight: 82, maxHeight: 82, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: 9)
                    .fill(selected ? TimelineColor.accent.opacity(0.12) : Color.primary.opacity(inMonth ? 0.035 : 0.012))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .stroke(selected ? TimelineColor.accent.opacity(0.75) : Color.primary.opacity(0.06), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .disabled(!inMonth)
        .accessibilityLabel("\(date.formatted(date: .complete, time: .omitted)), \(ISOWeek.label(for: date)), \(dayEvents.count) händelser")
    }

    private var yearView: some View {
        let year = calendar.component(.year, from: selectedDate)
        let columns = [GridItem(.flexible()), GridItem(.flexible())]
        return ScrollView {
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(1...12, id: \.self) { month in
                    Button {
                        var components = DateComponents()
                        components.year = year
                        components.month = month
                        components.day = 1
                        if let date = calendar.date(from: components) {
                            appState.selectedDate = date
                            mode = .month
                        }
                    } label: {
                        MiniMonthView(year: year, month: month, calendar: calendar)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Visa \(DateFormatter.monthName(month, year: year)) \(year)")
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
    }

    private var monthGridDates: [Date] {
        guard let interval = calendar.dateInterval(of: .month, for: selectedDate) else { return [] }
        let first = calendar.startOfDay(for: interval.start)
        let start = ISOWeek.startDate(containing: first)
        let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
        let lastWeekStart = ISOWeek.startDate(containing: lastDay)
        let end = calendar.date(byAdding: .day, value: 6, to: lastWeekStart) ?? lastDay
        let count = (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1
        return (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private func eventsFor(_ date: Date) -> [AgendaItem] {
        let interval = CalendarDayInterval(containing: date, calendar: calendar)
        return events
            .filter { interval.overlaps(start: $0.start, end: $0.end ?? $0.start) }
            .sorted { $0.start < $1.start }
    }

    private func calendarEventRow(_ item: AgendaItem) -> some View {
        Button {
            appState.selectedDate = item.start
            appState.selectedTab = .today
        } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(TimelineColor.event(item))
                    .frame(width: 4)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title).font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(item.isAllDay ? "Heldag" : item.start.formatted(date: .omitted, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Öppnar dagens agenda")
    }

    private func moveDate(by amount: Int) {
        let next: Date?
        switch mode {
        case .day:
            next = calendar.date(byAdding: .day, value: amount, to: calendar.startOfDay(for: selectedDate))
        case .week:
            next = calendar.date(byAdding: .weekOfYear, value: amount, to: ISOWeek.startDate(containing: selectedDate))
        case .month:
            next = CalendarPeriodNavigation.addingMonths(amount, to: selectedDate, calendar: calendar)
        case .year:
            next = CalendarPeriodNavigation.addingYears(amount, to: selectedDate, calendar: calendar)
        }
        if let next {
            appState.selectedDate = next
        }
    }

    private func scheduleEventRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(150))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            refreshEvents()
        }
    }

    private func refreshEvents() {
        appState.calendarAccess.refreshAuthorizationStatus()
        guard appState.calendarAccess.accessState.canReadEvents else {
            events = []
            return
        }
        let start: Date
        let end: Date
        switch mode {
        case .day:
            start = calendar.startOfDay(for: selectedDate)
            end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        case .week:
            start = ISOWeek.startDate(containing: selectedDate)
            end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        case .month:
            let interval = calendar.dateInterval(of: .month, for: selectedDate)
            start = interval?.start ?? calendar.startOfDay(for: selectedDate)
            end = interval?.end ?? start
        case .year:
            let interval = calendar.dateInterval(of: .year, for: selectedDate)
            start = interval?.start ?? calendar.startOfDay(for: selectedDate)
            end = interval?.end ?? start
        }
        events = appState.calendarAccess.fetchEvents(from: start, to: end, calendarIdentifiers: appState.visibleCalendarIdentifiers)
    }
}

private extension DateFormatter {
    static func monthName(_ month: Int, year: Int) -> String {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        let date = Calendar.current.date(from: components) ?? .now
        return date.formatted(.dateTime.month(.wide).locale(Locale(identifier: "sv_SE"))).capitalized
    }
}


private struct MiniMonthView: View {
    let year: Int
    let month: Int
    let calendar: Calendar

    private var monthDate: Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        return calendar.date(from: components) ?? .now
    }

    private var dates: [Date] {
        guard let interval = calendar.dateInterval(of: .month, for: monthDate) else { return [] }
        let start = ISOWeek.startDate(containing: interval.start)
        let last = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
        let lastWeek = ISOWeek.startDate(containing: last)
        let end = calendar.date(byAdding: .day, value: 6, to: lastWeek) ?? last
        let count = (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1
        return (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        let weeks = stride(from: 0, to: dates.count, by: 7).map { offset in
            Array(dates[offset..<min(offset + 7, dates.count)])
        }
        VStack(alignment: .leading, spacing: 7) {
            Text(DateFormatter.monthName(month, year: year))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
            HStack(spacing: 2) {
                ForEach(Array(["M", "T", "O", "T", "F", "L", "S"].enumerated()), id: \.offset) { entry in
                    Text(entry.element)
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(Array(weeks.enumerated()), id: \.offset) { entry in
                let week = entry.element
                HStack(spacing: 2) {
                    if let first = week.first {
                        Text(String(ISOWeek.number(for: first)))
                            .font(.system(size: 7, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 11)
                    }
                    ForEach(week, id: \.self) { date in
                        Text(date.formatted(.dateTime.day()))
                            .font(.system(size: 9))
                            .foregroundStyle(calendar.isDate(date, equalTo: monthDate, toGranularity: .month) ? Color.primary : Color.secondary.opacity(0.35))
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
    }
}
