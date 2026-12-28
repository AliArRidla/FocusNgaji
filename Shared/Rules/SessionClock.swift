//
//  SessionClock.swift
//  FocusNgaji
//
//  Effective focused time for a session, always excluding paused time
//  (DECISIONS.md T-03, S-06).
//
//  The engine keeps `elapsedSeconds` accumulated only while the session is
//  running; this type turns that number plus "when did the current run start"
//  into the time that actually counts.
//

import Foundation

enum SessionClock {
    /// Focused seconds so far, never counting paused time.
    ///
    /// - Parameters:
    ///   - recorded: `session.elapsedSeconds`, accumulated by the engine while
    ///     running and frozen on pause.
    ///   - runningSince: When the current uninterrupted run began. `nil` while
    ///     paused or after the session finished, in which case only `recorded`
    ///     counts.
    ///   - now: Evaluation time.
    static func focusedSeconds(recorded: Int, runningSince: Date?, now: Date) -> Int {
        guard let runningSince else { return max(0, recorded) }
        let sinceResume = max(0, Int(now.timeIntervalSince(runningSince)))
        return max(0, recorded) + sinceResume
    }

    /// The same, for a stored session.
    ///
    /// Finished sessions always report their recorded elapsed time, whatever
    /// `runningSince` says — the record is closed when the session ends.
    static func focusedSeconds(
        for session: FocusSession,
        runningSince: Date?,
        now: Date = .now
    ) -> Int {
        guard session.status == .running else { return max(0, session.elapsedSeconds) }
        return focusedSeconds(recorded: session.elapsedSeconds, runningSince: runningSince, now: now)
    }

    /// Planned focus seconds; `nil` for a stopwatch, which has no planned end.
    static func plannedSeconds(for session: FocusSession) -> Int? {
        guard !session.isStopwatch else { return nil }
        return max(0, session.plannedMinutes * 60)
    }

    /// Seconds left on a running countdown, rounded up so the timer shows
    /// `25:00` rather than `24:59` at the start. `nil` for a stopwatch or a
    /// session without a planned end.
    static func remainingSeconds(for session: FocusSession, now: Date = .now) -> Int? {
        guard !session.isStopwatch, let endDate = session.endDate else { return nil }
        return max(0, Int(ceil(endDate.timeIntervalSince(now))))
    }
}
