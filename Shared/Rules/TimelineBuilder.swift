//
//  TimelineBuilder.swift
//  FocusNgaji
//
//  Blocks for the weekly calendar day columns (DECISIONS.md T-05).
//
//  The calendar and the session list must describe the same sessions, so both
//  are built from the same finished sessions; this type only decides which
//  ones fall in a range, where they sit, and how long they are.
//

import Foundation

/// One block on the calendar, positioned by wall-clock time.
struct TimelineBlock: Identifiable, Equatable, Sendable {
    let sessionID: UUID
    let categoryID: UUID
    /// When the session started.
    let start: Date
    /// When it ended: completion date, planned end, or start plus elapsed time.
    let end: Date
    /// Focused seconds actually recorded (T-03), which can be shorter than
    /// `end - start` when the session ended before its planned end.
    let focusedSeconds: Int
    /// Manual entries are drawn the same way but may be marked in the UI (T-06).
    let isManual: Bool

    var id: UUID { sessionID }
}

enum TimelineBuilder {
    /// Blocks for the finished sessions that overlap `[from, to)`, ordered by
    /// start time (ties broken by session id so the order is deterministic).
    ///
    /// Running sessions are left out: the calendar is history, and a live
    /// session belongs on the focus screen.
    static func blocks(
        in sessions: [FocusSession],
        from: Date,
        to: Date
    ) -> [TimelineBlock] {
        sessions
            .filter { $0.status != .running }
            .compactMap { session -> TimelineBlock? in
                let start = session.startDate
                let rawEnd = session.completedDate
                    ?? session.endDate
                    ?? start.addingTimeInterval(TimeInterval(max(0, session.elapsedSeconds)))
                // A clock that reports completion before the start is clamped
                // rather than allowed to invert the block.
                let end = max(rawEnd, start)
                guard end > from, start < to else { return nil }

                return TimelineBlock(
                    sessionID: session.sessionID,
                    categoryID: session.categoryID,
                    start: start,
                    end: end,
                    focusedSeconds: max(0, session.elapsedSeconds),
                    isManual: session.isManual
                )
            }
            .sorted { lhs, rhs in
                if lhs.start == rhs.start {
                    return lhs.sessionID.uuidString < rhs.sessionID.uuidString
                }
                return lhs.start < rhs.start
            }
    }

    /// Blocks for a single day, a convenience for the week view.
    static func blocks(
        in sessions: [FocusSession],
        on day: Date,
        calendar: Calendar = .current
    ) -> [TimelineBlock] {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return blocks(in: sessions, from: start, to: end)
    }
}
