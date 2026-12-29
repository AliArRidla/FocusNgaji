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

/// Why the "+" form cannot be saved yet (#18).
enum ManualEntryValidationError: Equatable, Sendable, CaseIterable {
    /// No category is selected (or none exists yet).
    case missingCategory
    /// The duration is missing, not a whole number, or below one minute.
    case invalidDuration
    /// The duration exceeds `ManualEntryFactory.maximumMinutes`.
    case durationTooLong
    /// The start time is later than now.
    case startInFuture
}

enum ManualEntryFactory {
    /// Shortest accepted entry: one minute (a zero-length entry would break
    /// the timeline and inflate the session count for nothing).
    static let minimumMinutes = 1
    /// Longest accepted entry: ten hours, a sensible ceiling that still
    /// covers a full day of recitation in one sitting.
    static let maximumMinutes = 600

    /// Validation for the manual entry form. Returns an empty array when the
    /// entry can be saved; otherwise every problem that applies.
    ///
    /// The category is required, the duration must be a whole number of
    /// minutes inside `minimumMinutes...maximumMinutes`, and the start time
    /// cannot be in the future of `now`.
    static func validationErrors(
        categoryID: UUID?,
        start: Date,
        durationMinutes: Int?,
        now: Date = Date()
    ) -> [ManualEntryValidationError] {
        var errors: [ManualEntryValidationError] = []

        if categoryID == nil {
            errors.append(.missingCategory)
        }

        if let durationMinutes {
            if durationMinutes < minimumMinutes {
                errors.append(.invalidDuration)
            } else if durationMinutes > maximumMinutes {
                errors.append(.durationTooLong)
            }
        } else {
            errors.append(.invalidDuration)
        }

        if start > now {
            errors.append(.startInFuture)
        }

        return errors
    }

    /// Builds a completed manual session, or `nil` when the duration is
    /// outside `minimumMinutes...maximumMinutes`.
    ///
    /// - Parameters:
    ///   - categoryID: Owning `FocusCategory.id`.
    ///   - start: When the recitation happened; the entry's date.
    ///   - durationMinutes: Whole minutes, `1...600`.
    static func makeSession(
        categoryID: UUID,
        start: Date,
        durationMinutes: Int
    ) -> FocusSession? {
        guard (minimumMinutes...maximumMinutes).contains(durationMinutes) else { return nil }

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
