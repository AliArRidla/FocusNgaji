//
//  WeekTimelineView.swift
//  FocusNgaji
//
//  The week at a glance (#17, DECISIONS.md T-05, V-09): seven day columns on
//  a 24-hour axis, with every finished session drawn as a neutral `panel`
//  block that carries its category colour as a leading bar. Category colours
//  never fill the block or carry text (V-05, V-09). Overlapping blocks split
//  their day column into lanes (`DayBlockLayout`), and tapping a block opens
//  the session detail.
//

import SwiftUI

struct WeekTimelineView: View {
    let week: CalendarWeek
    let categoriesByID: [UUID: FocusCategory]
    let onSelect: (WeekSession) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    /// Vertical points per hour on the 24-hour axis.
    private let hourHeight: CGFloat = 28
    /// Width of the hour-label gutter on the left.
    private let hourLabelWidth: CGFloat = 34
    /// Minimum height of a block so short and zero-length sessions stay visible and tappable.
    private let minimumBlockHeight: CGFloat = 10
    /// Horizontal gap between lanes of the same day.
    private let laneGap: CGFloat = 1.5

    private var sessionsByID: [UUID: WeekSession] {
        Dictionary(
            week.sessions.map { ($0.block.sessionID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private var legendCategories: [FocusCategory] {
        let ids = Set(week.sessions.map(\.block.categoryID))
        return ids.compactMap { categoriesByID[$0] }.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            dayHeader
                .padding(.bottom, 8)

            timelinePlot

            if !legendCategories.isEmpty {
                legend
                    .padding(.top, 12)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Palette.surface.color,
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
    }

    // MARK: - Day headers

    private var dayHeader: some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(width: hourLabelWidth, height: 1)

            ForEach(week.days) { day in
                dayHeaderCell(day)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func dayHeaderCell(_ day: CalendarDay) -> some View {
        let isToday = calendar.isDate(day.date, inSameDayAs: Date())
        return VStack(spacing: 2) {
            Text(CalendarFormatting.shortWeekday(for: day.date, calendar: calendar, locale: locale))
                .font(Typography.caption)
                .foregroundStyle(isToday ? Palette.ink.color : Palette.inkSoft.color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(CalendarFormatting.dayNumber(for: day.date, calendar: calendar))
                .font(Typography.cardTitle)
                .monospacedDigit()
                .foregroundStyle(Palette.ink.color)

            Circle()
                .fill(isToday ? Palette.tomato.color : Color.clear)
                .frame(width: 5, height: 5)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(headerAccessibilityLabel(for: day, isToday: isToday)))
    }

    private func headerAccessibilityLabel(for day: CalendarDay, isToday: Bool) -> String {
        let date = CalendarFormatting.shortDay(for: day.date, calendar: calendar, locale: locale)
        return isToday ? "\(date), today" : date
    }

    // MARK: - Plot

    private var timelinePlot: some View {
        let totalHeight = hourHeight * 24
        return GeometryReader { geo in
            let plotWidth = max(0, geo.size.width - hourLabelWidth)
            let dayWidth = plotWidth / CGFloat(WeekTimeline.dayCount)
            let sessions = sessionsByID

            ZStack(alignment: .topLeading) {
                hourGrid(totalHeight: totalHeight, plotWidth: plotWidth)

                ForEach(Array(week.days.enumerated()), id: \.element.id) { index, day in
                    dayColumn(
                        day,
                        index: index,
                        dayWidth: dayWidth,
                        totalHeight: totalHeight,
                        sessions: sessions
                    )
                }

                // Quiet separators between the seven day columns.
                ForEach(1..<WeekTimeline.dayCount, id: \.self) { index in
                    Rectangle()
                        .fill(Palette.line.color.opacity(0.45))
                        .frame(width: 1, height: totalHeight)
                        .offset(x: hourLabelWidth + dayWidth * CGFloat(index), y: 0)
                }
            }
            .frame(width: geo.size.width, height: totalHeight, alignment: .topLeading)
        }
        .frame(height: totalHeight)
    }

    private func hourGrid(totalHeight: CGFloat, plotWidth: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(1...24, id: \.self) { hour in
                Rectangle()
                    .fill(Palette.line.color.opacity(hour % 3 == 0 ? 0.8 : 0.3))
                    .frame(width: plotWidth, height: 1)
                    .offset(x: hourLabelWidth, y: min(CGFloat(hour) * hourHeight, totalHeight - 1))
            }

            ForEach(Array(stride(from: 0, to: 24, by: 3)), id: \.self) { hour in
                Text(CalendarFormatting.hourLabel(hour))
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Palette.inkSoft.color)
                    .frame(width: hourLabelWidth - 6, alignment: .trailing)
                    .offset(y: max(0, CGFloat(hour) * hourHeight - 6))
                    .accessibilityHidden(true)
            }
        }
    }

    private func dayColumn(
        _ day: CalendarDay,
        index: Int,
        dayWidth: CGFloat,
        totalHeight: CGFloat,
        sessions: [UUID: WeekSession]
    ) -> some View {
        let dayStart = day.date
        let dayEnd = index + 1 < week.days.count ? week.days[index + 1].date : week.end
        let positioned = DayBlockLayout.layout(blocks: day.blocks, dayStart: dayStart, dayEnd: dayEnd)
        let columnWidth = max(0, dayWidth - 3)

        return ZStack(alignment: .topLeading) {
            ForEach(positioned) { item in
                if let session = sessions[item.block.sessionID] {
                    let laneWidth = columnWidth / CGFloat(max(1, item.laneCount))
                    let blockWidth = max(3, laneWidth - laneGap)
                    let x = hourLabelWidth + dayWidth * CGFloat(index) + 1.5 + laneWidth * CGFloat(item.laneIndex)
                    let rawY = CGFloat(item.startFraction) * totalHeight
                    let rawHeight = CGFloat(item.endFraction - item.startFraction) * totalHeight
                    let height = max(minimumBlockHeight, rawHeight)
                    let y = min(max(0, rawY), max(0, totalHeight - height))

                    Button {
                        onSelect(session)
                    } label: {
                        blockShape(
                            color: categoryColor(for: item.block.categoryID),
                            width: blockWidth,
                            height: height
                        )
                    }
                    .buttonStyle(.plain)
                    .frame(width: blockWidth, height: height)
                    .offset(x: x, y: y)
                    .accessibilityLabel(Text(accessibilityLabel(for: session)))
                    .accessibilityHint(Text("Opens session details"))
                }
            }
        }
    }

    /// Neutral `panel` card with a category-colour leading bar (V-09).
    private func blockShape(color: Color, width: CGFloat, height: CGFloat) -> some View {
        let corner = min(6, height / 2)
        let barWidth = min(3.5, max(2, width * 0.22))
        return RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(Palette.panel.color)
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: barWidth / 2, style: .continuous)
                    .fill(color)
                    .frame(width: barWidth)
                    .padding(.vertical, min(2, height * 0.15))
                    .padding(.leading, min(2, width * 0.1))
            }
            .shadow(color: Color.black.opacity(0.08), radius: 1.5, y: 1)
            .contentShape(Rectangle())
    }

    // MARK: - Legend

    private var legend: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(legendCategories) { category in
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color(hex: category.colorHex) ?? Palette.tomato.color)
                            .frame(width: 7, height: 7)
                        Text(category.name)
                            .font(Typography.caption)
                            .foregroundStyle(Palette.inkSoft.color)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text(category.name))
                }
            }
        }
    }

    // MARK: - Helpers

    private func categoryColor(for categoryID: UUID) -> Color {
        let hex = categoriesByID[categoryID]?.colorHex ?? TomatoPileProvider.fallbackColorHex
        return Color(hex: hex) ?? Palette.tomato.color
    }

    private func accessibilityLabel(for session: WeekSession) -> String {
        let block = session.block
        let categoryName = categoriesByID[block.categoryID]?.name ?? "Session"
        let date = CalendarFormatting.shortDay(for: block.start, calendar: calendar, locale: locale)
        let time = CalendarFormatting.timeRange(
            from: block.start,
            to: block.end,
            calendar: calendar,
            locale: locale
        )
        let duration = FocusTimeFormatter.spokenString(forSeconds: block.focusedSeconds)
        let status = block.isManual
            ? "Manual entry"
            : CalendarFormatting.statusLabel(for: session.status)
        return "\(categoryName), \(date), \(time), \(duration), \(status)"
    }
}

#if DEBUG
#Preview("Week timeline — light") {
    WeekTimelinePreview.content
        .preferredColorScheme(.light)
}

#Preview("Week timeline — dark") {
    WeekTimelinePreview.content
        .preferredColorScheme(.dark)
}

private enum WeekTimelinePreview {
    struct Sample {
        let week: CalendarWeek
        let categories: [UUID: FocusCategory]
    }

    @MainActor
    static var sample: Sample {
        let calendar = Calendar.current
        let tilawah = FocusCategory(name: "Tilawah", colorHex: "#EE7D2B", sortOrder: 0)
        let hafalan = FocusCategory(name: "Hafalan", colorHex: "#7C9A6E", sortOrder: 1)
        let murajaah = FocusCategory(name: "Murajaah", colorHex: "#6F7FB0", sortOrder: 2)
        let tafsir = FocusCategory(name: "Tafsir", colorHex: "#C9A45C", sortOrder: 3)

        let weekStart = WeekTimeline.weekStart(containing: Date(), calendar: calendar)
        let today = calendar.startOfDay(for: Date())
        func at(_ dayOffset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        func timed(_ category: FocusCategory, _ start: Date, _ minutes: Int) -> FocusSession {
            FocusSession(
                categoryID: category.id,
                startDate: start,
                endDate: start.addingTimeInterval(TimeInterval(minutes * 60)),
                plannedMinutes: minutes,
                status: .completed,
                stopReason: .timeUp,
                completedDate: start.addingTimeInterval(TimeInterval(minutes * 60)),
                elapsedSeconds: minutes * 60,
                tomatoSpawned: true
            )
        }

        let sessions: [FocusSession] = [
            timed(tilawah, at(0, 8, 15), 25),
            timed(tafsir, at(0, 13, 0), 30),
            timed(hafalan, at(1, 9, 0), 25),
            timed(murajaah, at(1, 9, 10), 25),
            timed(tilawah, at(2, 20, 30), 45),
            ManualEntryFactory.makeSession(categoryID: hafalan.id, start: at(4, 6, 30), durationMinutes: 40),
        ].compactMap { $0 }

        let week = WeekTimeline.week(startingAt: weekStart, in: sessions, calendar: calendar)
        let map = Dictionary(
            [tilawah, hafalan, murajaah, tafsir].map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return Sample(week: week, categories: map)
    }

    @MainActor
    static var content: some View {
        let sample = Self.sample
        return ZStack {
            ScreenBackground(style: .canvas)
            WeekTimelineView(week: sample.week, categoriesByID: sample.categories) { _ in }
                .padding(24)
        }
    }
}
#endif
