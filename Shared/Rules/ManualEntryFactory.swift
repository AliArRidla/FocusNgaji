//
//  ManualEntryFactory.swift
//  FocusNgaji
//
//  Turns the "+" form on the weekly calendar into a stored session
//  (DECISIONS.md T-06).
//
//  A manual entry is a real completed session: it counts for statistics, the
//  streak, and the tomato pile exactly like a timer that ran to its end.
//  Keeping the construction here means the form and future intent/siri
//  shortcuts build identical rows.
//

import Foundation

enum ManualEntryFactory {
    /// Builds a completed manual session, or `nil` when the duration is
    /// below one minute (a zero-length entry would break the timeline and
    /// inflate the session count for nothing).
    ///
    /// - Parameters:
    ///   - categoryID: Owning `FocusCategory.id`.
    ///   - start: When the recitation happened; the entry's date.
    ///   - durationMinutes: Whole minutes, at least 1.
    static func makeSession(
        categoryID: UUID,
        start: Date,
        durationMinutes: Int
    ) -> FocusSession? {
        guard durationMinutes >= 1 else { return nil }

        let seconds = durationMinutes * 60
        return FocusSession(
            categoryID: categoryID,
            startDate: start,
            endDate: start.addingTimeInterval(TimeInterval(seconds)),
            plannedMinutes: durationMinutes,
            isStopwatch: false,
            isManual: true,
            status: .completed,
            stopReason: .timeUp,
            completedDate: start.addingTimeInterval(TimeInterval(seconds)),
            elapsedSeconds: seconds,
            tomatoSpawned: true
        )
    }
}
