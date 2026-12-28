//
//  StreakCalculator.swift
//  FocusNgaji
//
//  Consecutive days with at least one completed session (DECISIONS.md T-06,
//  and the "gentle streak" of the summary page).
//
//  A streak never punishes the user for today being unfinished: if today has
//  no session yet, the count simply runs from yesterday. Ending today with
//  nothing still shows yesterday's streak; a streak only breaks the day after
//  a completed day is missed.
//

import Foundation

enum StreakCalculator {
    /// Whether the day containing `date` holds at least one completed session.
    ///
    /// Manual entries are stored as completed, so they keep a streak alive
    /// (T-06). Stopped and interrupted sessions do not, even with a yellow
    /// tomato — the streak counts *days you showed up and finished*.
    static func hasCompletedSession(
        on date: Date,
        sessions: [FocusSession],
        calendar: Calendar = .current
    ) -> Bool {
        let day = calendar.startOfDay(for: date)
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { return false }
        return sessions.contains { session in
            guard session.status == .completed else { return false }
            let timestamp = session.completedDate ?? session.startDate
            return timestamp >= day && timestamp < nextDay
        }
    }

    /// Current streak: how many consecutive days end with `date` (or
    /// yesterday, when today is still empty) and each hold a completed session.
    static func streak(
        asOf date: Date = .now,
        sessions: [FocusSession],
        calendar: Calendar = .current
    ) -> Int {
        let today = calendar.startOfDay(for: date)
        // Gentle streak: today is not over yet, so count from yesterday when
        // today has nothing; otherwise the streak is broken today and shows 0.
        let anchor = hasCompletedSession(on: today, sessions: sessions, calendar: calendar)
            ? today
            : calendar.date(byAdding: .day, value: -1, to: today)

        guard let start = anchor else { return 0 }

        var count = 0
        var cursor = start
        while hasCompletedSession(on: cursor, sessions: sessions, calendar: calendar) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }
}
