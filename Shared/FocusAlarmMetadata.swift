//
//  FocusAlarmMetadata.swift
//  FocusNgaji
//
//  Compiled into both the app and the widget extension: AlarmKit uses the same
//  metadata for the alarm alert and the Live Activity (DECISIONS.md S-09).
//

import Foundation
import AlarmKit

/// What the alarm alert and the Live Activity know about a running session.
///
/// A snapshot taken when the session starts and frozen for its length — the
/// countdown itself is owned by AlarmKit, not by this value.
struct FocusAlarmMetadata: AlarmMetadata {
    /// The session id, which is also the AlarmKit alarm id.
    var sessionID: UUID
    /// Category the session belongs to.
    var categoryID: UUID
    /// Category name at start time; shown on the Live Activity.
    var categoryName: String
    /// Category colour (hex) at start time; the Live Activity colours its label with it.
    var categoryColorHex: String
    /// Planned focus length in minutes.
    var plannedMinutes: Int
    /// Sessions completed today when this one started.
    var completedToday: Int
    /// Focus minutes from completed sessions today when this one started.
    var focusedMinutesToday: Int

    init(
        sessionID: UUID,
        categoryID: UUID,
        categoryName: String,
        categoryColorHex: String,
        plannedMinutes: Int,
        completedToday: Int = 0,
        focusedMinutesToday: Int = 0
    ) {
        self.sessionID = sessionID
        self.categoryID = categoryID
        self.categoryName = categoryName
        self.categoryColorHex = categoryColorHex
        self.plannedMinutes = plannedMinutes
        self.completedToday = completedToday
        self.focusedMinutesToday = focusedMinutesToday
    }
}
