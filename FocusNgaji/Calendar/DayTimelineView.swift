//
//  DayTimelineView.swift
//  FocusNgaji
//
//  Scrolling 24-hour timeline with one wide column per day. Sessions are
//  rounded blocks filled with their category colour, showing name and
//  focused duration. Overlaps split into lanes (`DayBlockLayout`).
//

import SwiftUI

struct DayTimelineView: View {
    let dates: [Date]
    let sessions: [FocusSession]
    let categoriesByID: [UUID: FocusCategory]
    let onSelect: (WeekSession) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    private let hourHeight: CGFloat = 120
    private let gutterWidth: CGFloat = 74
    private let trailingInset: CGFloat = 20
    private var isWeek: Bool { dates.count == 7 }
    private var columnGap: CGFloat { isWeek ? 8.5 : 9 }
    private var minimumBlockHeight: CGFloat { isWeek ? 28 : 44 }
    /// Breathing room between back-to-back blocks.
    private let blockSpacing: CGFloat = 4

    private struct Column {
        let start: Date
        let end: Date
        let day: CalendarDay?
        let sessions: [UUID: WeekSession]
    }

    /// One column per visible date. Neighbouring dates usually share a week
    /// (always, in week mode), so each distinct week is built once by
    /// `WeekTimeline.week` and reused instead of recomputed per column.
    private var columns: [Column] {
        var builtWeeks: [Date: (days: [CalendarDay], sessions: [UUID: WeekSession])] = [:]
        return dates.map { date in
            let start = calendar.startOfDay(for: date)
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
            let weekStart = WeekTimeline.weekStart(containing: date, calendar: calendar)
            let built: (days: [CalendarDay], sessions: [UUID: WeekSession])
            if let cached = builtWeeks[weekStart] {
                built = cached
            } else {
                let week = WeekTimeline.week(
                    startingAt: weekStart,
                    in: sessions,
                    calendar: calendar
                )
                built = (
                    days: week.days,
                    sessions: Dictionary(
                        week.sessions.map { ($0.block.sessionID, $0) },
                        uniquingKeysWith: { first, _ in first }
                    )
                )
                builtWeeks[weekStart] = built
            }
            return Column(
                start: start,
                end: end,
                day: built.days.first { calendar.isDate($0.date, inSameDayAs: date) },
                sessions: built.sessions
            )
        }
    }

    var body: some View {
        let columns = self.columns

        ScrollViewReader { proxy in
            ScrollView {
                ZStack(alignment: .topLeading) {
                    hourGrid

                    GeometryReader { geo in
                        let count = CGFloat(max(1, columns.count))
                        let available = geo.size.width - gutterWidth - trailingInset - columnGap * (count - 1)
                        let width = max(0, available / count)

                        ForEach(Array(columns.enumerated()), id: \.element.start) { index, column in
                            blocks(for: column, width: width)
                                .offset(x: gutterWidth + (width + columnGap) * CGFloat(index))
                        }
                    }
                }
                .frame(height: hourHeight * 24)
                .padding(.vertical, 12)
            }
            .onAppear { scroll(proxy, columns: columns) }
            .onChange(of: dates) { _, _ in scroll(proxy, columns: columns) }
        }
    }

    /// Opens at the first session of the visible days, else the current hour.
    private func scroll(_ proxy: ScrollViewProxy, columns: [Column]) {
        let hours = columns.flatMap { column in
            (column.day?.blocks ?? []).map { calendar.component(.hour, from: $0.start) }
        }
        proxy.scrollTo(hours.min() ?? calendar.component(.hour, from: Date()), anchor: .top)
    }

    private var hourGrid: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { hour in
                HStack(spacing: 0) {
                    Text("\(CalendarFormatting.hourLabel(hour)):00")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.inkSoft.color.opacity(0.7))
                        .frame(width: gutterWidth - 14, alignment: .trailing)
                        .padding(.trailing, 14)

                    Line()
                        .stroke(Palette.line.color, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                        .frame(height: 1)
                }
                .frame(height: 14)
                .offset(y: -7)
                .frame(height: hourHeight, alignment: .top)
                .id(hour)
                .accessibilityHidden(true)
            }
        }
    }

    private func blocks(for column: Column, width: CGFloat) -> some View {
        let totalHeight = hourHeight * 24
        let positioned = DayBlockLayout.layout(
            blocks: column.day?.blocks ?? [],
            dayStart: column.start,
            dayEnd: column.end,
            minimumDuration: TimeInterval(minimumBlockHeight / hourHeight) * 3600
        )

        return ZStack(alignment: .topLeading) {
            ForEach(positioned) { item in
                if let session = column.sessions[item.block.sessionID] {
                    let laneWidth = width / CGFloat(item.laneCount)
                    let rawHeight = CGFloat(item.endFraction - item.startFraction) * totalHeight
                    let height = max(minimumBlockHeight, rawHeight) - blockSpacing
                    let y = min(CGFloat(item.startFraction) * totalHeight, totalHeight - height)

                    Button {
                        onSelect(session)
                    } label: {
                        SessionBlock(
                            category: categoriesByID[item.block.categoryID],
                            focusedSeconds: session.block.focusedSeconds,
                            height: height,
                            columnCount: dates.count
                        )
                    }
                    .buttonStyle(.plain)
                    .frame(width: max(0, laneWidth - (item.laneCount > 1 ? 3 : 0)), height: height)
                    .offset(x: laneWidth * CGFloat(item.laneIndex), y: y)
                    .accessibilityLabel(Text(accessibilityLabel(for: session)))
                    .accessibilityHint(Text("Opens session details"))
                }
            }
        }
    }

    private func accessibilityLabel(for session: WeekSession) -> String {
        let block = session.block
        let name = categoriesByID[block.categoryID]?.name ?? "Session"
        let date = CalendarFormatting.shortDay(for: block.start, calendar: calendar, locale: locale)
        let time = CalendarFormatting.timeRange(from: block.start, to: block.end, calendar: calendar, locale: locale)
        let duration = FocusTimeFormatter.spokenString(forSeconds: block.focusedSeconds)
        let status = block.isManual ? "Manual entry" : CalendarFormatting.statusLabel(for: session.status)
        return "\(name), \(date), \(time), \(duration), \(status)"
    }
}

private struct SessionBlock: View {
    let category: FocusCategory?
    let focusedSeconds: Int
    let height: CGFloat
    /// 1 = name and duration on one row, 2 = stacked, 7 = colour bar only.
    let columnCount: Int

    private var color: Color {
        Color(hex: category?.colorHex ?? TomatoPileProvider.fallbackColorHex) ?? Palette.tomato.color
    }

    private var name: some View {
        Text(category?.name ?? "Session")
            .foregroundStyle(.white)
    }

    private var duration: some View {
        Text(FocusTimeFormatter.shortDuration(forSeconds: focusedSeconds)
            .replacingOccurrences(of: " ", with: ""))
            .foregroundStyle(.black.opacity(0.3))
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(18, height / 2.5), style: .continuous)

        Color.clear
            .overlay(alignment: .topLeading) { label }
            .clipShape(shape)
            .liquidGlass(in: shape, tint: color.opacity(0.85), interactive: true)
            .contentShape(shape)
    }

    @ViewBuilder
    private var label: some View {
        if columnCount < 7 {
            Group {
                if columnCount == 1 {
                    HStack(alignment: .firstTextBaseline) {
                        name
                        Spacer(minLength: 8)
                        duration
                    }
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        name
                        if height >= 36 { duration }
                    }
                }
            }
            .font(.system(size: 14, weight: .heavy, design: .rounded))
            .lineLimit(1)
            .padding(.horizontal, 16)
            .padding(.top, max(3, min(14, (height - 34) / 2 + 4)))
        }
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
