//
//  CalendarPage.swift
//  FocusNgaji
//
//  Weekly calendar page, revealed by swiping right from Home (H-05, #17;
//  DECISIONS.md T-05, T-06). Defaults to the current week and navigates
//  across weeks with the chevrons; shows the week's finished sessions as
//  neutral timeline blocks with category-colour accents (V-09), a session
//  list (category, time, duration, status/tomato), session detail on tap,
//  and a "+" button that opens manual time entry (#18).
//

import SwiftData
import SwiftUI

struct CalendarPage: View {
    let onBack: () -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \FocusCategory.sortOrder) private var categories: [FocusCategory]
    @Query(sort: \FocusSession.startDate, order: .reverse) private var sessions: [FocusSession]

    /// Start of the week currently on screen; begins on the current week.
    @State private var weekStart: Date = WeekTimeline.weekStart(containing: Date())
    @State private var selectedSession: WeekSession?
    @State private var showManualEntry = false

    var body: some View {
        PagerPageScaffold(
            title: "Calendar",
            subtitle: "Your week at a glance",
            onBack: onBack,
            accessory: {
                CircleIconButton(systemImage: "plus", accessibilityLabel: "Add entry") {
                    showManualEntry = true
                }
            }
        ) {
            weekNavigator
            timelineCard
            sessionsSection
        }
        .sheet(isPresented: $showManualEntry) {
            ManualEntryView(categories: activeCategories) { session in
                revealWeek(containing: session.startDate)
            }
        }
        .sheet(item: $selectedSession) { session in
            SessionDetailView(
                session: session,
                category: categoriesByID[session.block.categoryID]
            )
            .presentationDetents([.fraction(0.72), .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Palette.canvas.color)
        }
    }

    // MARK: - Derived state

    private var currentWeekStart: Date {
        WeekTimeline.weekStart(containing: Date(), calendar: calendar)
    }

    private var week: CalendarWeek {
        WeekTimeline.week(startingAt: weekStart, in: sessions, calendar: calendar)
    }

    private var categoriesByID: [UUID: FocusCategory] {
        Dictionary(
            categories.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private var activeCategories: [FocusCategory] {
        categories.filter { !$0.isArchived }
    }

    private var isShowingCurrentWeek: Bool {
        week.start == currentWeekStart
    }

    private var weekSummaryText: String {
        CalendarFormatting.weekSummary(
            sessionCount: week.sessions.count,
            focusedSeconds: week.sessions.reduce(0) { $0 + $1.block.focusedSeconds }
        )
    }

    // MARK: - Week navigator

    private var weekNavigator: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                CircleIconButton(systemImage: "chevron.left", accessibilityLabel: "Previous week") {
                    shiftWeek(by: -1)
                }

                VStack(spacing: 3) {
                    Text(WeekTimeline.title(forWeekStarting: week.start, calendar: calendar, locale: locale))
                        .font(Typography.cardTitle)
                        .foregroundStyle(Palette.ink.color)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .accessibilityAddTraits(.isHeader)

                    Text(weekSummaryText)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                }
                .frame(maxWidth: .infinity)

                CircleIconButton(systemImage: "chevron.right", accessibilityLabel: "Next week") {
                    shiftWeek(by: 1)
                }
            }

            if !isShowingCurrentWeek {
                PillButton("This week", systemImage: "calendar", variant: .tonal) {
                    revealWeek(containing: Date())
                }
                .accessibilityHint(Text("Jumps back to the current week"))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Timeline

    @ViewBuilder
    private var timelineCard: some View {
        if week.sessions.isEmpty {
            emptyTimeline
        } else {
            WeekTimelineView(
                week: week,
                categoriesByID: categoriesByID
            ) { session in
                selectedSession = session
            }
        }
    }

    private var emptyTimeline: some View {
        CardPanel {
            HStack(alignment: .top, spacing: 14) {
                PagePlaceholderIcon(systemName: "calendar")

                VStack(alignment: .leading, spacing: 4) {
                    Text("No sessions this week")
                        .font(Typography.cardTitle)
                        .foregroundStyle(Palette.ink.color)

                    Text("Start a focus session from Home, or tap + to log ngaji time you did without the timer.")
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Session list

    private var sessionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                "Sessions",
                subtitle: week.sessions.isEmpty ? nil : weekSummaryText
            )

            if week.sessions.isEmpty {
                Text("Finished sessions for this week will be listed here.")
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                CardPanel(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(week.sessions.enumerated()), id: \.element.id) { index, session in
                            if index > 0 {
                                Rectangle()
                                    .fill(Palette.line.color)
                                    .frame(height: 1)
                                    .padding(.leading, 42)
                            }

                            Button {
                                selectedSession = session
                            } label: {
                                SessionRow(
                                    session: session,
                                    category: categoriesByID[session.block.categoryID],
                                    calendar: calendar,
                                    locale: locale
                                )
                            }
                            .buttonStyle(SessionRowButtonStyle())
                        }
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private func shiftWeek(by weeks: Int) {
        let target = WeekTimeline.shiftingWeek(weekStart, by: weeks, calendar: calendar)
        if reduceMotion {
            weekStart = target
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                weekStart = target
            }
        }
    }

    /// Shows `date`'s week — used by "This week" and after saving a manual
    /// entry so the new row is visible immediately even if it was logged in
    /// another week.
    private func revealWeek(containing date: Date) {
        let target = WeekTimeline.weekStart(containing: date, calendar: calendar)
        if reduceMotion {
            weekStart = target
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                weekStart = target
            }
        }
    }
}

// MARK: - Session row

private struct SessionRow: View {
    let session: WeekSession
    let category: FocusCategory?
    let calendar: Calendar
    let locale: Locale

    private var block: TimelineBlock { session.block }

    private var categoryName: String {
        category?.name ?? "Session"
    }

    private var categoryColor: Color {
        let hex = category?.colorHex ?? TomatoPileProvider.fallbackColorHex
        return Color(hex: hex) ?? Palette.tomato.color
    }

    private var statusText: String {
        block.isManual ? "Manual entry" : CalendarFormatting.statusLabel(for: session.status)
    }

    private var dateAndTimeText: String {
        let date = CalendarFormatting.shortDay(for: block.start, calendar: calendar, locale: locale)
        let time = CalendarFormatting.timeRange(
            from: block.start,
            to: block.end,
            calendar: calendar,
            locale: locale
        )
        return "\(date) · \(time)"
    }

    private var accessibilityLabel: String {
        let date = CalendarFormatting.shortDay(for: block.start, calendar: calendar, locale: locale)
        let time = CalendarFormatting.timeRange(
            from: block.start,
            to: block.end,
            calendar: calendar,
            locale: locale
        )
        let duration = FocusTimeFormatter.spokenString(forSeconds: block.focusedSeconds)
        let tomato = CalendarFormatting.tomatoLabel(for: session.outcome)
        return "\(categoryName), \(date), \(time), \(duration), \(statusText), \(tomato)"
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Circle()
                .fill(categoryColor)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(categoryName)
                    .font(Typography.bodyEmphasis)
                    .foregroundStyle(Palette.ink.color)
                    .lineLimit(1)

                Text(dateAndTimeText)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(FocusTimeFormatter.shortDuration(forSeconds: block.focusedSeconds))
                    .font(Typography.duration)
                    .foregroundStyle(Palette.ink.color)

                HStack(spacing: 5) {
                    TomatoDot(outcome: session.outcome)

                    Text(statusText)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityLabel))
        .accessibilityAddTraits(.isButton)
    }
}

private struct SessionRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}

#if DEBUG
#Preview("Calendar — light") {
    CalendarPage(onBack: {})
        .modelContainer(CalendarPreviewData.container())
        .preferredColorScheme(.light)
}

#Preview("Calendar — dark") {
    CalendarPage(onBack: {})
        .modelContainer(CalendarPreviewData.container())
        .preferredColorScheme(.dark)
}

private enum CalendarPreviewData {
    @MainActor
    static func container() -> ModelContainer {
        let configuration = ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)
        let container: ModelContainer
        do {
            container = try ModelContainer(
                for: FocusCategory.self, FocusSession.self,
                configurations: configuration
            )
        } catch {
            fatalError("Preview container failed: \(error)")
        }

        let context = container.mainContext
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        let tilawah = FocusCategory(name: "Tilawah", colorHex: "#EE7D2B", systemImage: "book", sortOrder: 0)
        let hafalan = FocusCategory(name: "Hafalan", colorHex: "#7C9A6E", systemImage: "brain.head.profile", sortOrder: 1)
        let murajaah = FocusCategory(name: "Murajaah", colorHex: "#6F7FB0", systemImage: "arrow.triangle.2.circlepath", sortOrder: 2)
        let tafsir = FocusCategory(name: "Tafsir", colorHex: "#C9A45C", systemImage: "lightbulb", sortOrder: 3)
        context.insert(tilawah)
        context.insert(hafalan)
        context.insert(murajaah)
        context.insert(tafsir)

        func at(_ offset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: offset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        func completed(_ category: FocusCategory, _ start: Date, _ minutes: Int) -> FocusSession {
            let end = start.addingTimeInterval(TimeInterval(minutes * 60))
            return FocusSession(
                categoryID: category.id,
                startDate: start,
                endDate: end,
                plannedMinutes: minutes,
                status: .completed,
                stopReason: .timeUp,
                completedDate: end,
                elapsedSeconds: minutes * 60,
                tomatoSpawned: true
            )
        }

        context.insert(completed(tilawah, at(-1, 9), 25))
        context.insert(completed(hafalan, at(0, 8, 15), 25))
        context.insert(completed(tafsir, at(0, 16), 30))
        if let manual = ManualEntryFactory.makeSession(
            categoryID: murajaah.id,
            start: at(0, 19, 30),
            durationMinutes: 40
        ) {
            context.insert(manual)
        }
        try? context.save()
        return container
    }
}
#endif
