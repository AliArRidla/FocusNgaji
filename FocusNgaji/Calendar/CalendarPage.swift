//
//  CalendarPage.swift
//  FocusNgaji
//
//  Calendar page (H-05, H-06, #17): back arrow to Home, day title with
//  view-mode menu and "+", a week strip, and a scrolling day timeline showing
//  1 day, 2 days, or the whole week (with the selected day as the last column
//  in 1/2-day mode). Content scrolls underneath a Liquid Glass header that
//  stays pinned at the top.
//
//  The page paints the flat `canvas` itself only when it is used outside the
//  pager (`pagerDrawsBackdrop` is false, e.g. previews); inside `PagerCanvas`
//  the pager's shared backdrop shows through, so the page has no opaque
//  background of its own (V-08).
//

import SwiftData
import SwiftUI

struct CalendarPage: View {
    let onBack: () -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.pagerDrawsBackdrop) private var pagerDrawsBackdrop

    @Query(sort: \FocusCategory.sortOrder) private var categories: [FocusCategory]
    @Query(sort: \FocusSession.startDate, order: .reverse) private var sessions: [FocusSession]

    @AppStorage("calendar.visibleDayCount") private var visibleDayCount = 2
    @State private var selectedDate = Date()
    @State private var selectedSession: WeekSession?
    @State private var showManualEntry = false

    var body: some View {
        ZStack {
            if !pagerDrawsBackdrop {
                ScreenBackground(style: .canvas)
            }

            DayTimelineView(
                dates: visibleDates,
                sessions: sessions,
                categoriesByID: categoriesByID
            ) { session in
                selectedSession = session
            }
            .glassHeader {
                header
            }
        }
        .accessibilityAction(.escape, onBack)
        .sheet(isPresented: $showManualEntry) {
            ManualEntryView(categories: categories.filter { !$0.isArchived }) { session in
                selectedDate = session.startDate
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

    private var categoriesByID: [UUID: FocusCategory] {
        Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Oldest first, so the selected day is the right-most column.
    private var visibleDates: [Date] {
        switch mode {
        case 1: return [selectedDate]
        case 7: return weekDates
        default: return [shifted(by: -1), selectedDate]
        }
    }

    /// 1, 2 or 7 (week). Anything else stored earlier falls back to 2.
    private var mode: Int {
        [1, 2, 7].contains(visibleDayCount) ? visibleDayCount : 2
    }

    private var weekDates: [Date] {
        let start = WeekTimeline.weekStart(containing: selectedDate, calendar: calendar)
        return (0..<WeekTimeline.dayCount).compactMap {
            calendar.date(byAdding: .day, value: $0, to: start)
        }
    }

    private func shifted(by days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: selectedDate) ?? selectedDate
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 18) {
            HStack(spacing: 10) {
                CircleIconButton(
                    systemImage: "chevron.left",
                    accessibilityLabel: "Back to Home",
                    action: onBack
                )

                Text(CalendarFormatting.dayTitle(for: selectedDate, calendar: calendar, locale: locale))
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.ink.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 8)

                modeMenu

                Button {
                    showManualEntry = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Palette.ink.color)
                        .frame(width: 40, height: 40)
                        .liquidGlass(in: Circle(), interactive: true)
                }
                .accessibilityLabel(Text("Add entry"))
            }
            .padding(.horizontal, 28)

            weekStrip
        }
        .padding(.top, 16)
        .padding(.bottom, 16)
    }

    private var modeMenu: some View {
        Menu {
            Picker("Days shown", selection: $visibleDayCount) {
                Text("1 day").tag(1)
                Text("2 days").tag(2)
                Text("Week").tag(7)
            }
            Divider()
            Button("Previous week") { selectedDate = shifted(by: -7) }
            Button("Next week") { selectedDate = shifted(by: 7) }
            Button("Today") { selectedDate = Date() }
        } label: {
            HStack(spacing: 5) {
                Text(mode == 7 ? "Week" : "\(mode)D")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(Palette.ink.color)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .liquidGlass(in: Capsule(), interactive: true)
        }
    }

    private var weekStrip: some View {
        let dates = weekDates
        let selected = dates.firstIndex { calendar.isDate($0, inSameDayAs: selectedDate) }
        // In 2D the previous day is joined to the selected one, when both are in this week.
        let joined: Int? = mode == 2 ? selected.flatMap { $0 > 0 ? $0 - 1 : nil } : nil

        return HStack(spacing: 7) {
            ForEach(Array(dates.enumerated()), id: \.element) { index, date in
                let isSelected = index == selected
                let isJoinedPrevious = index == joined
                let isInShape = joined != nil && (isSelected || isJoinedPrevious)

                Button {
                    selectedDate = date
                } label: {
                    VStack(spacing: 2) {
                        Text(CalendarFormatting.narrowWeekday(for: date, calendar: calendar, locale: locale))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                        Text(CalendarFormatting.dayNumber(for: date, calendar: calendar))
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                    }
                    .foregroundStyle(
                        isSelected ? Color.white
                            : isJoinedPrevious ? Palette.tomato.color : Palette.inkSoft.color
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background {
                        if !isInShape {
                            Color.clear.liquidGlass(
                                in: RoundedRectangle(cornerRadius: 17, style: .continuous),
                                tint: isSelected ? Palette.tomato.color : nil
                            )
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CalendarFormatting.shortDay(for: date, calendar: calendar, locale: locale)))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .background {
            if let joined {
                GeometryReader { geo in
                    let cell = (geo.size.width - 7 * 6) / 7
                    JoinedDaysShape(cellWidth: cell, gap: 7)
                        .fill(LinearGradient(
                            stops: [
                                .init(color: Palette.tomato.color.opacity(0.25), location: 0.4),
                                .init(color: Palette.tomato.color, location: 0.6),
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: cell * 2 + 7)
                        .liquidGlass(in: JoinedDaysShape(cellWidth: cell, gap: 7))
                        .offset(x: (cell + 7) * CGFloat(joined))
                }
            }
        }
        .padding(.horizontal, 19)
    }
}

/// Two day pills connected by a pinched neck.
private struct JoinedDaysShape: Shape {
    let cellWidth: CGFloat
    let gap: CGFloat

    func path(in rect: CGRect) -> Path {
        let corner = CGSize(width: 17, height: 17)
        let left = CGRect(x: rect.minX, y: rect.minY, width: cellWidth, height: rect.height)
        let right = left.offsetBy(dx: cellWidth + gap, dy: 0)
        let start = left.maxX - 12
        let end = right.minX + 12
        let mid = (start + end) / 2
        let pinch: CGFloat = 7

        var neck = Path()
        neck.move(to: CGPoint(x: start, y: rect.minY))
        neck.addCurve(
            to: CGPoint(x: end, y: rect.minY),
            control1: CGPoint(x: mid - 5, y: rect.minY + pinch * 1.33),
            control2: CGPoint(x: mid + 5, y: rect.minY + pinch * 1.33)
        )
        neck.addLine(to: CGPoint(x: end, y: rect.maxY))
        neck.addCurve(
            to: CGPoint(x: start, y: rect.maxY),
            control1: CGPoint(x: mid + 5, y: rect.maxY - pinch * 1.33),
            control2: CGPoint(x: mid - 5, y: rect.maxY - pinch * 1.33)
        )
        neck.closeSubpath()

        return Path(roundedRect: left, cornerSize: corner, style: .continuous)
            .union(neck)
            .union(Path(roundedRect: right, cornerSize: corner, style: .continuous))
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
