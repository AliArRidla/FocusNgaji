//
//  SessionClock.swift
//  FocusNgaji
//
//  Effective focused time for a session (DECISIONS.md T-03).
//
//  v1 has no pause (S-06): a session starts, runs, and stops. The engine
//  accumulates `elapsedSeconds` while the session runs; this type turns that
//  number plus "when did the current run begin" into the time that counts.
//

import Foundation

enum SessionClock {
    /// Focused seconds so far: time already recorded plus the time since the
    /// current run began.
    ///
    /// - Parameters:
    ///   - recorded: `session.elapsedSeconds`, accumulated before the current
    ///     run (for a session that has only run once, `0`).
    ///   - runningSince: When the current uninterrupted run began. `nil` when
    ///     no run is in progress (or after the session finished), in which
    ///     case only `recorded` counts.
    ///   - now: Evaluation time.
    static func focusedSeconds(recorded: Int, runningSince: Date?, now: Date) -> Int {
        guard let runningSince else { return max(0, recorded) }
        let sinceStart = max(0, Int(now.timeIntervalSince(runningSince)))
        return max(0, recorded) + sinceStart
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

    /// Focused seconds recorded when a session ends at `endedAt`.
    ///
    /// Time from `startDate` to the end, never negative and never more than a
    /// countdown's planned length (a session that finishes, or rings past its
    /// `endDate`, records its planned time, not more). Stopwatches are uncapped.
    static func elapsedSeconds(for session: FocusSession, endedAt: Date) -> Int {
        let ran = max(0, Int(endedAt.timeIntervalSince(session.startDate)))
        guard let planned = plannedSeconds(for: session) else { return ran }
        return min(ran, planned)
    }

    /// Seconds left on a running countdown, rounded up so the timer shows
    /// `25:00` rather than `24:59` at the start. `nil` for a stopwatch or a
    /// session without a planned end.
    static func remainingSeconds(for session: FocusSession, now: Date = .now) -> Int? {
        guard !session.isStopwatch, let endDate = session.endDate else { return nil }
        return max(0, Int(ceil(endDate.timeIntervalSince(now))))
    }
}
