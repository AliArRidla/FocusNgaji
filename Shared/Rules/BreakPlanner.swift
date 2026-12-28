//
//  BreakPlanner.swift
//  FocusNgaji
//
//  Whether the next break is short or long (DECISIONS.md S-03, S-05).
//
//  Breaks are never `FocusSession`s and never appear in statistics, history,
//  or the tomato pile (ARCHITECTURE.md §3), so this planner is plain state
//  that the session engine owns while the app runs.
//

import Foundation

/// The break offered after a focus session.
enum BreakKind: Equatable, Sendable {
    case short
    case long
}

/// Counts completed focus sessions since the last long break.
struct BreakPlanner: Equatable, Sendable {
    /// Completed focus sessions before a long break is due (default 4, S-03).
    /// Always at least 1, so a nonsensical setting cannot deadlock the cycle.
    let interval: Int
    /// Completed sessions since the last long break was offered.
    private(set) var completedCount: Int

    /// - Parameters:
    ///   - interval: Cycles per long break; clamped to at least 1.
    ///   - completedCount: Restored progress through the cycle; clamped to at least 0.
    init(
        interval: Int = AppSettings.Defaults.longBreakInterval,
        completedCount: Int = 0
    ) {
        self.interval = max(1, interval)
        self.completedCount = max(0, completedCount)
    }

    /// The break to offer after one more focus session finished.
    ///
    /// Reaching `interval` offers the long break and starts the cycle over, so
    /// the sequence for the default interval of 4 is
    /// short, short, short, long, short, …
    mutating func breakAfterCompletion() -> BreakKind {
        completedCount += 1
        guard completedCount >= interval else { return .short }
        completedCount = 0
        return .long
    }

    /// Whether the *next* completed session will trigger the long break.
    ///
    /// Useful for a "long break after 1 more" hint on the completion screen.
    var willNextBreakBeLong: Bool {
        completedCount + 1 >= interval
    }

    /// Progress through the current cycle, for a "3 of 4" indicator.
    var cycleProgress: Int { completedCount }
}
