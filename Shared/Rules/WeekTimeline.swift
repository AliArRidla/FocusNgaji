//
//  WeekTimeline.swift
//  FocusNgaji
//
//  The weekly calendar's data model (DECISIONS.md T-05; ARCHITECTURE.md §4).
//
//  `TimelineBuilder` answers "which finished sessions overlap this range?";
//  this type turns that answer into one calendar week: seven day columns with
//  their clipped blocks, plus the week's sessions once for the list and the
//  detail sheet. Pure Foundation, so the calendar, the widget, and the tests
//  all agree on where a week starts and which day a block belongs to.
//

import Foundation

/// A `TimelineBlock` clipped to one day column, so a session that crosses
/// midnight still fills the right part of each day.
struct DayBlock: Identifiable, Equatable, Sendable {
    let sessionID: UUID
    let categoryID: UUID
    /// Start of the visible portion (never before the day's start).
    let start: Date
    /// End of the visible portion (never after the day's end).
    let end: Date
    /// Focused seconds of the whole session, not only the visible portion.
    let focusedSeconds: Int
    let isManual: Bool

    var id: UUID { sessionID }
}

/// One day column of the week.
struct CalendarDay: Identifiable, Equatable, Sendable {
    /// Start of the day (midnight in the calendar that built the week).
    let date: Date
    /// Blocks overlapping this day, in the same deterministic order as the
    /// week's own blocks.
    let blocks: [DayBlock]

    var id: Date { date }
}

/// A finished session in the week: its unclipped timeline block plus what the
/// session list and detail sheet display.
struct WeekSession: Identifiable, Equatable, Sendable {
    let block: TimelineBlock
    let status: SessionStatus
    let outcome: TomatoOutcome
    /// Minutes the session was planned for; 0 for a stopwatch session.
    let plannedMinutes: Int

    var id: UUID { block.sessionID }
}

/// One calendar week: seven days and the finished sessions that overlap it.
struct CalendarWeek: Equatable, Sendable {
    /// Start of the first day.
    let start: Date
    /// Exclusive end: start of the day after the last day.
    let end: Date
    /// Exactly seven day columns, the first starting on `start`.
    let days: [CalendarDay]
    /// Finished sessions overlapping the week, each once, ordered by start
    /// time (ties broken by session id).
    let sessions: [WeekSession]
}

enum WeekTimeline {
    /// Number of day columns in a calendar week.
    static let dayCount = 7

    // MARK: - Week boundaries

    /// Start of the week containing `date` (midnight of the calendar's first
    /// weekday), so the calendar defaults to the current week wherever the
    /// system's first weekday is Monday, Sunday, or anything else.
    static func weekStart(containing date: Date, calendar: Calendar = .current) -> Date {
        if let interval = calendar.dateInterval(of: .weekOfYear, for: date) {
            return interval.start
        }
        return calendar.startOfDay(for: date)
    }

    /// Exclusive end of the week starting at `weekStart` (midnight of the day
    /// after its seventh day).
    static func weekEnd(startingAt weekStart: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: dayCount, to: weekStart)
            ?? weekStart.addingTimeInterval(TimeInterval(dayCount) * 86_400)
    }

    /// Moves a week by `weeks` (negative goes back). Any date in a week is
    /// accepted; the result is always the start of the target week.
    static func shiftingWeek(_ weekStart: Date, by weeks: Int, calendar: Calendar = .current) -> Date {
        let anchor = self.weekStart(containing: weekStart, calendar: calendar)
        let shifted = calendar.date(byAdding: .day, value: weeks * dayCount, to: anchor)
            ?? anchor.addingTimeInterval(TimeInterval(weeks * dayCount) * 86_400)
        return self.weekStart(containing: shifted, calendar: calendar)
    }

    // MARK: - Building a week

    /// Builds the week containing `date`.
    static func week(
        containing date: Date,
        in sessions: [FocusSession],
        calendar: Calendar = .current
    ) -> CalendarWeek {
        week(
            startingAt: weekStart(containing: date, calendar: calendar),
            in: sessions,
            calendar: calendar
        )
    }

    /// Builds the week whose first day is `weekStart` (any date in the week is
    /// normalized to its start). Sessions are read once: the week's blocks
    /// feed both the day columns (clipped) and the session list (unclipped),
    /// so the timeline and the list always describe the same sessions.
    static func week(
        startingAt weekStart: Date,
        in sessions: [FocusSession],
        calendar: Calendar = .current
    ) -> CalendarWeek {
        let start = self.weekStart(containing: weekStart, calendar: calendar)
        let end = weekEnd(startingAt: start, calendar: calendar)

        let blocks = TimelineBuilder.blocks(in: sessions, from: start, to: end)
        let sessionsByID = Dictionary(
            sessions.map { ($0.sessionID, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        let weekSessions = blocks.compactMap { block -> WeekSession? in
            guard let session = sessionsByID[block.sessionID] else { return nil }
            return WeekSession(
                block: block,
                status: session.status,
                outcome: TomatoRules.outcome(for: session),
                plannedMinutes: session.plannedMinutes
            )
        }

        var dayStarts: [Date] = []
        dayStarts.reserveCapacity(dayCount)
        for offset in 0..<dayCount {
            let day = calendar.date(byAdding: .day, value: offset, to: start)
                ?? start.addingTimeInterval(TimeInterval(offset) * 86_400)
            dayStarts.append(day)
        }

        let days: [CalendarDay] = (0..<dayCount).map { index in
            let dayStart = dayStarts[index]
            let dayEnd = index + 1 < dayCount ? dayStarts[index + 1] : end
            return CalendarDay(
                date: dayStart,
                blocks: blocks.compactMap { block in
                    clipped(block, toDayStartingAt: dayStart, endingAt: dayEnd)
                }
            )
        }

        return CalendarWeek(start: start, end: end, days: days, sessions: weekSessions)
    }

    // MARK: - Title

    /// Localized title for the week, e.g. "Dec 7 – 13, 2026",
    /// "Nov 30 – Dec 6, 2026", or "Dec 28, 2026 – Jan 3, 2027".
    static func title(
        forWeekStarting weekStart: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        let start = self.weekStart(containing: weekStart, calendar: calendar)
        let lastDay = calendar.date(byAdding: .day, value: dayCount - 1, to: start) ?? start
        let startParts = calendar.dateComponents([.year, .month], from: start)
        let endParts = calendar.dateComponents([.year, .month], from: lastDay)

        let startMonthDay = format(start, template: "MMMd", calendar: calendar, locale: locale)
        let endMonthDay = format(lastDay, template: "MMMd", calendar: calendar, locale: locale)
        let year = format(start, template: "y", calendar: calendar, locale: locale)

        if startParts.year == endParts.year && startParts.month == endParts.month {
            let endDay = format(lastDay, template: "d", calendar: calendar, locale: locale)
            return "\(startMonthDay) – \(endDay), \(year)"
        }
        if startParts.year == endParts.year {
            return "\(startMonthDay) – \(endMonthDay), \(year)"
        }
        let startMonthDayYear = format(start, template: "MMMdy", calendar: calendar, locale: locale)
        let endMonthDayYear = format(lastDay, template: "MMMdy", calendar: calendar, locale: locale)
        return "\(startMonthDayYear) – \(endMonthDayYear)"
    }

    // MARK: - Helpers

    /// Clips a week block to one day column. A block belongs to every day it
    /// overlaps; a zero-length block belongs to the day it starts on.
    private static func clipped(
        _ block: TimelineBlock,
        toDayStartingAt dayStart: Date,
        endingAt dayEnd: Date
    ) -> DayBlock? {
        let overlaps = block.end > dayStart && block.start < dayEnd
        let startsHere = block.start >= dayStart && block.start < dayEnd
        guard overlaps || startsHere else { return nil }

        let clippedStart = max(block.start, dayStart)
        let clippedEnd = max(clippedStart, min(block.end, dayEnd))
        return DayBlock(
            sessionID: block.sessionID,
            categoryID: block.categoryID,
            start: clippedStart,
            end: clippedEnd,
            focusedSeconds: block.focusedSeconds,
            isManual: block.isManual
        )
    }

    private static func format(
        _ date: Date,
        template: String,
        calendar: Calendar,
        locale: Locale
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }
}
