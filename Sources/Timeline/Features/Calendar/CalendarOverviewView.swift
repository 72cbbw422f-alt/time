import SwiftUI
import EventKit

private enum CalendarDisplayMode: String, CaseIterable, Identifiable {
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
        NavigationStack {
            VStack(spacing: 14) {
                HStack(alignment: .center) {
                    TimelineScreenTitle(
                        title: "Kalender",
                        subtitle: "Din tid, samlad på ett ställe",
                        symbol: "calendar"
                    )
                    Spacer()
                    Button {
                        withAnimation(.snappy(duration: 0.25)) { appState.selectedDate = .now }
                    } label: {
                        Text("Idag")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(TimelineColor.accent)
                            .padding(.horizontal, 17)
                            .padding(.vertical, 11)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(TimelineColor.accent.opacity(0.20), lineWidth: 1))
                    }
                }
                .padding(.horizontal, horizontalSizeClass == .regular ? 24 : 18)
                .padding(.top, 8)

                TimelineSectionCard(tint: TimelineColor.violet, padding: 9) {
                    Picker("Vy", selection: $mode) {
                        ForEach(CalendarDisplayMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 4)
                }

                calendarAccessBanner

                TimelineSectionCard(tint: TimelineColor.sky, padding: 13) {
                    HStack(spacing: 14) {
                        Button {
                            moveDate(by: -1)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 13, weight: .bold))
                                .frame(width: 34, height: 34)
                                .background(.thinMaterial, in: Circle())
                        }
                        .accessibilityLabel("Föregående period")
                        Spacer(minLength: 4)
                        VStack(spacing: 3) {
                            Text(periodTitle)
                                .font(.system(.headline, design: .serif, weight: .semibold))
                                .contentTransition(.numericText())
                                .multilineTextAlignment(.center)
                            Text(mode == .month ? ISOWeek.label(for: selectedDate) : "TIMELINE · \(mode.rawValue.lowercased())")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .tracking(1.1)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Button {
                            moveDate(by: 1)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .frame(width: 34, height: 34)
                                .background(.thinMaterial, in: Circle())
                        }
                        .accessibilityLabel("Nästa period")
                    }
                    .padding(.horizontal, 4)
                }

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
            .background { TimelineAuroraBackground() }
            .toolbar(.hidden, for: .navigationBar)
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

    @ViewBuilder
    private var calendarAccessBanner: some View {
        if !appState.calendarAccess.accessState.canReadEvents {
            let state = appState.calendarAccess.accessState
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "calendar.badge.exclamationmark")
                    .font(.title3)
                    .foregroundStyle(TimelineColor.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Apple Kalender är inte tillgänglig")
                        .font(.subheadline.weight(.semibold))
                    Text(calendarAccessMessage(for: state))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if state == .notDetermined {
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
            .padding(.horizontal, horizontalSizeClass == .regular ? 24 : 14)
            .accessibilityElement(children: .contain)
        }
    }

    private func calendarAccessMessage(for state: CalendarAccessState) -> String {
        switch state {
        case .notDetermined:
            "Anslut för att visa dina riktiga kalenderhändelser här."
        case .writeOnly:
            "Åtkomsten tillåter bara att skapa händelser. Läsbehörighet krävs för att visa kalendern."
        case .denied:
            "Kalenderåtkomst har nekats. Ändra behörigheten i iOS-inställningarna."
        case .restricted:
            "Kalenderåtkomst begränsas av enheten eller dess inställningar."
        case .unknown:
            "Kalenderbehörigheten kunde inte fastställas. Kontrollera inställningarna och försök igen."
        case .fullAccess:
            ""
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
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                TimelineSectionCard(tint: TimelineColor.mint, padding: 14) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(selectedDate.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "sv_SE"))).capitalized)
                                .font(.system(.title2, design: .serif, weight: .semibold))
                            Text(selectedDate.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "sv_SE"))).capitalized)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(ISOWeek.label(for: selectedDate))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(TimelineColor.accent)
                            Text(dayEvents.isEmpty ? "Ledig dag" : "\(dayEvents.count) \(dayEvents.count == 1 ? "händelse" : "händelser")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if dayEvents.isEmpty {
                    TimelineSectionCard(tint: TimelineColor.sky, padding: 22) {
                        ContentUnavailableView("Inga händelser", systemImage: "sun.max", description: Text("Den här dagen är fri i dina anslutna kalendrar."))
                            .frame(maxWidth: .infinity, minHeight: 150)
                    }
                } else {
                    TimelineSectionCard(tint: TimelineColor.sky, padding: 10) {
                        VStack(spacing: 8) {
                            ForEach(dayEvents) { event in
                                calendarEventRow(event)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, horizontalSizeClass == .regular ? 24 : 14)
            .padding(.vertical, 12)
            .frame(maxWidth: 980)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background { TimelineAuroraBackground() }
    }

    private var weekView: some View {
        let dates = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: ISOWeek.startDate(containing: selectedDate)) }
        let totalEvents = dates.reduce(0) { $0 + eventsFor($1).count }
        let columns = [GridItem(.adaptive(minimum: horizontalSizeClass == .regular ? 250 : 310), spacing: 12, alignment: .top)]

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                TimelineSectionCard(tint: TimelineColor.violet, padding: 14) {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ISOWeek.label(for: selectedDate))
                                .font(.system(.title2, design: .serif, weight: .semibold))
                                .foregroundStyle(TimelineColor.accent)
                            Text(ISOWeek.weekRangeLabel(for: selectedDate))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text("\(totalEvents)")
                                .font(.title2.weight(.bold).monospacedDigit())
                            Text(totalEvents == 1 ? "händelse" : "händelser")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                    ForEach(dates, id: \.self) { date in
                        let dayEvents = eventsFor(date)
                        TimelineSectionCard(
                            tint: calendar.isDateInToday(date) ? TimelineColor.mint : TimelineColor.sky,
                            padding: 12
                        ) {
                            VStack(alignment: .leading, spacing: 10) {
                                Button {
                                    appState.selectedDate = date
                                    mode = .day
                                } label: {
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "sv_SE"))).capitalized)
                                                .font(.headline.weight(.semibold))
                                            Text(date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "sv_SE"))))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        if calendar.isDateInToday(date) {
                                            Text("Idag")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(TimelineColor.accent)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(TimelineColor.accent.opacity(0.12), in: Capsule())
                                        }
                                        Spacer()
                                        Text("\(dayEvents.count)")
                                            .font(.caption.weight(.bold).monospacedDigit())
                                            .foregroundStyle(TimelineColor.accent)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 5)
                                            .background(TimelineColor.accent.opacity(0.1), in: Capsule())
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Visa dag: \(date.formatted(date: .complete, time: .omitted)), \(ISOWeek.label(for: date)), \(dayEvents.count) \(dayEvents.count == 1 ? "händelse" : "händelser")")

                                if dayEvents.isEmpty {
                                    Label("Inget planerat", systemImage: "sun.max")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                } else {
                                    ForEach(dayEvents) { event in calendarEventRow(event) }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, horizontalSizeClass == .regular ? 24 : 14)
            .padding(.vertical, 12)
            .padding(.bottom, 20)
            .frame(maxWidth: 1120)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private var monthView: some View {
        let dates = monthGridDates.filter {
            calendar.isDate($0, equalTo: selectedDate, toGranularity: .month)
        }
        // Preserve the actual Monday–Sunday grid rows before hiding adjacent-month
        // days. Chunking the filtered dates shifts week boundaries whenever a
        // month starts midweek and can assign the wrong ISO week number.
        let weeks = stride(from: 0, to: monthGridDates.count, by: 7).map { offset in
            Array(monthGridDates[offset..<min(offset + 7, monthGridDates.count)])
                .filter { calendar.isDate($0, equalTo: selectedDate, toGranularity: .month) }
        }.filter { !$0.isEmpty }
        let monthTitle = selectedDate.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "sv_SE"))).capitalized
        let activeDays = activeMonthDays

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // A visual month overview replaces the traditional boxed calendar grid.
                TimelineSectionCard(tint: TimelineColor.violet, padding: 18) {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("MÅNADENS FLÖDE")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .tracking(2.2)
                                    .foregroundStyle(TimelineColor.accent)
                                Text(monthTitle)
                                    .font(.system(size: 31, weight: .semibold, design: .serif, relativeTo: .largeTitle))
                                    .contentTransition(.numericText())
                                Text("\(ISOWeek.label(for: dates.first ?? selectedDate)) – \(ISOWeek.label(for: dates.last ?? selectedDate))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(monthEvents.count)")
                                    .font(.system(size: 32, weight: .bold, design: .rounded, relativeTo: .largeTitle).monospacedDigit())
                                    .foregroundStyle(TimelineColor.accent)
                                Text("HÄNDELSER")
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .tracking(1.2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        HStack(alignment: .bottom, spacing: 7) {
                            ForEach(Array(weeks.enumerated()), id: \.offset) { entry in
                                let week = entry.element
                                let count = week.reduce(0) { $0 + eventsFor($1).count }
                                VStack(spacing: 6) {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [TimelineColor.sky.opacity(0.55), TimelineColor.accent.opacity(0.95)],
                                                startPoint: .bottom,
                                                endPoint: .top
                                            )
                                        )
                                        .frame(height: CGFloat(max(7, min(48, count * 5 + 7))))
                                    Text("v.\(ISOWeek.number(for: week[0]))")
                                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .accessibilityLabel("Vecka \(ISOWeek.number(for: week[0])), \(count) \(count == 1 ? "händelse" : "händelser")")
                            }
                        }
                        .frame(height: 72, alignment: .bottom)

                        HStack(spacing: 0) {
                            monthHeroMetric(value: "\(activeDays)", label: "aktiva dagar", symbol: "sparkles", tint: TimelineColor.mint)
                            Spacer(minLength: 8)
                            monthHeroMetric(value: "\(calendar.range(of: .day, in: .month, for: selectedDate)?.count ?? 0)", label: "dagar", symbol: "sun.max", tint: TimelineColor.violet)
                            Spacer(minLength: 8)
                            monthHeroMetric(value: ISOWeek.label(for: selectedDate), label: "vald vecka", symbol: "number", tint: TimelineColor.sky)
                        }
                    }
                }

                HStack(alignment: .firstTextBaseline) {
                    Text("Dagarna")
                        .font(.system(.title2, design: .serif, weight: .semibold))
                    Spacer()
                    Text("Tryck på en dag för detaljer")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 3)

                ForEach(Array(weeks.enumerated()), id: \.offset) { entry in
                    monthFlowWeek(entry.element)
                }
            }
            .padding(.horizontal, horizontalSizeClass == .regular ? 24 : 14)
            .padding(.vertical, 12)
            .padding(.bottom, 28)
            .frame(maxWidth: 980)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private func monthHeroMetric(value: String, label: String, symbol: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(label, systemImage: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
        }
    }

    private func monthFlowWeek(_ dates: [Date]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                Text("v. \(ISOWeek.number(for: dates[0]))")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(TimelineColor.accent)
                Capsule().fill(TimelineColor.accent.opacity(0.22)).frame(height: 1)
                Text(weekRangeText(dates))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            VStack(spacing: 5) {
                ForEach(dates, id: \.self) { date in
                    monthFlowDayRow(date)
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(TimelineColor.sky.opacity(0.13), lineWidth: 1)
        }
    }

    private func weekRangeText(_ dates: [Date]) -> String {
        let first = dates[0].formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "sv_SE")))
        let last = dates[dates.count - 1].formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "sv_SE")))
        return "\(first) – \(last)"
    }

    private func monthFlowDayRow(_ date: Date) -> some View {
        let dayEvents = eventsFor(date)
        let selected = calendar.isDate(date, inSameDayAs: selectedDate)
        let today = calendar.isDateInToday(date)
        let dayName = date.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "sv_SE"))).uppercased()
        let dayNumber = date.formatted(.dateTime.day())
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                appState.selectedDate = date
            }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(spacing: 3) {
                    Text(dayName)
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundStyle(selected ? Color.white.opacity(0.85) : Color.secondary)
                    Text(dayNumber)
                        .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(selected ? Color.white : (today ? TimelineColor.accent : Color.primary))
                    if today {
                        Circle().fill(selected ? Color.white : TimelineColor.accent).frame(width: 5, height: 5)
                    }
                }
                .frame(width: 42)

                RoundedRectangle(cornerRadius: 2)
                    .fill(dayEvents.first.map { TimelineColor.event($0) } ?? TimelineColor.sky.opacity(0.2))
                    .frame(width: 3, height: 38)

                VStack(alignment: .leading, spacing: 5) {
                    if dayEvents.isEmpty {
                        Text("Luft i kalendern")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(selected ? Color.white.opacity(0.85) : Color.secondary)
                    } else {
                        ForEach(Array(dayEvents.prefix(2))) { event in
                            monthFlowEventLabel(event, selected: selected)
                        }
                        if dayEvents.count > 2 {
                            Text("+\(dayEvents.count - 2) fler händelser")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(selected ? Color.white.opacity(0.8) : TimelineColor.accent)
                                .padding(.leading, 13)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(selected ? TimelineColor.accent.opacity(0.9) : Color.primary.opacity(dayEvents.isEmpty ? 0.018 : 0.035))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(date.formatted(date: .complete, time: .omitted)), \(ISOWeek.label(for: date)), \(dayEvents.count) \(dayEvents.count == 1 ? "händelse" : "händelser")")
        .accessibilityHint("Öppnar dagens händelser och låter dig välja datum.")
    }

    private func monthFlowEventLabel(_ event: AgendaItem, selected: Bool) -> some View {
        HStack(spacing: 7) {
            Circle().fill(selected ? Color.white : TimelineColor.event(event)).frame(width: 6, height: 6)
            Text(event.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(selected ? Color.white : Color.primary)
            Spacer(minLength: 4)
            Text(eventTimeLabel(event))
                .font(.system(size: 10, weight: .medium, design: .rounded, relativeTo: .caption))
                .foregroundStyle(selected ? Color.white.opacity(0.78) : Color.secondary)
        }
    }

    private var monthEvents: [AgendaItem] {
        guard let interval = calendar.dateInterval(of: .month, for: selectedDate) else { return [] }
        return events.filter {
            $0.start < interval.end &&
            $0.resolvedEndDate(using: calendar) > interval.start
        }
    }

    private var activeMonthDays: Int {
        CalendarActiveDayCounter.count(events, in: selectedDate, calendar: calendar)
    }

    private func eventTimeLabel(_ event: AgendaItem) -> String {
        if event.isAllDay {
            let end = event.resolvedEndDate(using: calendar)
            let lastIncludedDay = end > event.start
                ? calendar.date(byAdding: .second, value: -1, to: end) ?? end
                : event.start
            if !calendar.isDate(event.start, inSameDayAs: lastIncludedDay) {
                let startLabel = event.start.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "sv_SE")))
                let endLabel = lastIncludedDay.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "sv_SE")))
                return "Heldag · \(startLabel)–\(endLabel)"
            }
            return "Heldag"
        }
        let end = event.resolvedEndDate(using: calendar)
        let startTime = event.start.formatted(date: .omitted, time: .shortened)
        let endTime = end.formatted(date: .omitted, time: .shortened)
        if calendar.isDate(event.start, inSameDayAs: end) {
            return "\(startTime)–\(endTime)"
        }
        let startLabel = event.start.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(Locale(identifier: "sv_SE")))
        let endLabel = end.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(Locale(identifier: "sv_SE")))
        return "\(startLabel)–\(endLabel)"
    }

    private var yearView: some View {
        let year = calendar.component(.year, from: selectedDate)
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 14),
            count: horizontalSizeClass == .regular ? 3 : 2
        )
        let yearEvents: Int = {
            guard let interval = calendar.dateInterval(of: .year, for: selectedDate) else {
                return events.count
            }
            // The fetch also includes adjacent-year spillover for complete ISO
            // weeks; keep the headline total scoped to the selected calendar year.
            return events.filter {
                $0.start < interval.end &&
                $0.resolvedEndDate(using: calendar) > interval.start
            }.count
        }()
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                TimelineSectionCard(tint: TimelineColor.violet, padding: 14) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(String(year))
                                .font(.system(.largeTitle, design: .serif, weight: .bold))
                            Text("Årsöversikt · ISO-veckor")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text("\(yearEvents)")
                                .font(.title2.weight(.bold).monospacedDigit())
                                .foregroundStyle(TimelineColor.accent)
                            Text(yearEvents == 1 ? "händelse" : "händelser")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(1...12, id: \.self) { month in
                        let monthEventCount = eventCount(inMonth: month, year: year)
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
                            TimelineSectionCard(
                                tint: month == calendar.component(.month, from: .now) && year == calendar.component(.year, from: .now)
                                    ? TimelineColor.mint
                                    : TimelineColor.violet,
                                padding: 8
                            ) {
                                VStack(alignment: .leading, spacing: 7) {
                                    HStack {
                                        Text(DateFormatter.monthName(month, year: year, calendar: calendar))
                                            .font(.headline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        Text("\(monthEventCount)")
                                            .font(.caption.weight(.bold).monospacedDigit())
                                            .foregroundStyle(TimelineColor.accent)
                                    }
                                    MiniMonthView(year: year, month: month, calendar: calendar)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            "Visa \(DateFormatter.monthName(month, year: year, calendar: calendar)) \(year), \(monthEventCount) \(monthEventCount == 1 ? "händelse" : "händelser")"
                        )
                        .accessibilityHint("Öppnar månadens kalenderöversikt.")
                    }
                }
            }
            .padding(.horizontal, horizontalSizeClass == .regular ? 24 : 14)
            .padding(.vertical, 12)
            .padding(.bottom, 20)
            .frame(maxWidth: 1120)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    /// Counts every event intersecting the displayed month, including
    /// multi-day events that began in the previous month.
    private func eventCount(inMonth month: Int, year: Int) -> Int {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        guard let monthDate = calendar.date(from: components) else { return 0 }
        return CalendarMonthEventCounter.count(events, in: monthDate, calendar: calendar)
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
            .filter { interval.overlaps($0, calendar: calendar) }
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
                    HStack(spacing: 7) {
                        Text(eventTimeLabel(item))
                        if let location = item.locationTitle, !location.isEmpty {
                            Label(location, systemImage: "mappin.and.ellipse")
                                .lineLimit(1)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.regularMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        TimelineColor.event(item).opacity(0.13),
                                        .clear,
                                        TimelineColor.violet.opacity(0.035)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                TimelineColor.event(item).opacity(0.38),
                                Color.white.opacity(0.10),
                                TimelineColor.event(item).opacity(0.12)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            }
            .shadow(color: TimelineColor.event(item).opacity(0.055), radius: 10, x: 0, y: 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.title), \(eventTimeLabel(item))\(item.locationTitle.map { ", \($0)" } ?? "")")
        .accessibilityHint("Öppnar händelsen i agendan.")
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
            // The month grid includes the leading and trailing days needed to
            // complete ISO weeks. Fetch those too so visible cells never look
            // empty merely because their date belongs to an adjacent month.
            let visibleDates = monthGridDates
            if let firstVisibleDay = visibleDates.first,
               let lastVisibleDay = visibleDates.last,
               let dayAfterGrid = calendar.date(byAdding: .day, value: 1, to: lastVisibleDay) {
                start = calendar.startOfDay(for: firstVisibleDay)
                end = dayAfterGrid
            } else {
                let interval = calendar.dateInterval(of: .month, for: selectedDate)
                start = interval?.start ?? calendar.startOfDay(for: selectedDate)
                end = interval?.end ?? start
            }
        case .year:
            // Mini-month grids show the complete ISO weeks at both year
            // boundaries. Fetch those adjacent dates too, otherwise events
            // in the visible December/January spillover cells appear missing.
            if let interval = calendar.dateInterval(of: .year, for: selectedDate) {
                let firstVisibleDay = ISOWeek.startDate(containing: interval.start)
                let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
                let lastVisibleWeek = ISOWeek.startDate(containing: lastDay)
                start = firstVisibleDay
                end = calendar.date(byAdding: .day, value: 7, to: lastVisibleWeek) ?? interval.end
            } else {
                start = calendar.startOfDay(for: selectedDate)
                end = calendar.date(byAdding: .year, value: 1, to: start) ?? start
            }
        }
        events = appState.calendarAccess.fetchEvents(from: start, to: end, calendarIdentifiers: appState.visibleCalendarIdentifiers)
    }
}

private extension DateFormatter {
    static func monthName(_ month: Int, year: Int, calendar: Calendar) -> String {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        let date = calendar.date(from: components) ?? .now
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
            Text(DateFormatter.monthName(month, year: year, calendar: calendar))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
            HStack(spacing: 2) {
                ForEach(Array(["M", "T", "O", "T", "F", "L", "S"].enumerated()), id: \.offset) { entry in
                    Text(entry.element)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(Array(weeks.enumerated()), id: \.offset) { entry in
                let week = entry.element
                HStack(spacing: 2) {
                    if let first = week.first {
                        Text(String(ISOWeek.number(for: first)))
                            .font(.caption2.weight(.medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 18)
                    }
                    ForEach(week, id: \.self) { date in
                        Text(date.formatted(.dateTime.day()))
                            .font(.caption2.monospacedDigit())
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
