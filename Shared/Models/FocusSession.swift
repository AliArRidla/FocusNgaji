//
//  FocusSession.swift
//  FocusNgaji
//
//  Created by Ali on 26/12/26.
//

import Foundation
import SwiftData

/// One focus (or break-free tilawah) session: countdown, stopwatch, or manual entry.
///
/// Mirrors `ARCHITECTURE.md` §3. Enums are stored as raw strings (`statusRaw`,
/// `stopReasonRaw`) and exposed through the typed `status` / `stopReason`
/// accessors below. All stored properties carry defaults so the model stays
/// lightweight to build and migration-friendly for a future sync (P-04).
@Model
final class FocusSession {
    /// Also used as the AlarmKit alarm id.
    var sessionID: UUID = UUID()
    /// Reference to `FocusCategory.id` (plain UUID, no `@Relationship`).
    var categoryID: UUID = UUID()
    var startDate: Date = Date()
    /// Planned end, recomputed on pause/extend. `nil` while a stopwatch runs.
    var endDate: Date?
    /// 0 for stopwatch.
    var plannedMinutes: Int = 25
    var isStopwatch: Bool = false
    /// Manual entries are created already completed.
    var isManual: Bool = false
    /// Raw value of `SessionStatus`.
    var statusRaw: String = SessionStatus.running.rawValue
    /// Raw value of `StopReason`; `nil` while running.
    var stopReasonRaw: String?
    /// When the session ended or was logged.
    var completedDate: Date?
    /// Actual focused time, excluding pauses; drives yellow-tomato rule and statistics.
    var elapsedSeconds: Int = 0
    /// Prevents double-spawning in the tomato scene.
    var tomatoSpawned: Bool = false
    /// Set while paused; `nil` otherwise.
    var pausedRemainingSeconds: Int?

    /// - Parameters:
    ///   - sessionID: AlarmKit alarm id; defaults to a fresh UUID.
    ///   - categoryID: Owning category (required).
    ///   - startDate: Defaults to now.
    ///   - endDate: Planned end; `nil` by default.
    ///   - plannedMinutes: Defaults to 25; pass 0 for stopwatch.
    ///   - isStopwatch: Defaults to `false`.
    ///   - isManual: Defaults to `false`.
    ///   - status: Typed status; stored as `statusRaw`. Defaults to `.running`.
    ///   - stopReason: Typed reason; stored as `stopReasonRaw`. Defaults to `nil`.
    ///   - completedDate: Defaults to `nil`.
    ///   - elapsedSeconds: Defaults to 0.
    ///   - tomatoSpawned: Defaults to `false`.
    ///   - pausedRemainingSeconds: Defaults to `nil`.
    init(
        sessionID: UUID = UUID(),
        categoryID: UUID,
        startDate: Date = Date(),
        endDate: Date? = nil,
        plannedMinutes: Int = 25,
        isStopwatch: Bool = false,
        isManual: Bool = false,
        status: SessionStatus = .running,
        stopReason: StopReason? = nil,
        completedDate: Date? = nil,
        elapsedSeconds: Int = 0,
        tomatoSpawned: Bool = false,
        pausedRemainingSeconds: Int? = nil
    ) {
        self.sessionID = sessionID
        self.categoryID = categoryID
        self.startDate = startDate
        self.endDate = endDate
        self.plannedMinutes = plannedMinutes
        self.isStopwatch = isStopwatch
        self.isManual = isManual
        self.statusRaw = status.rawValue
        self.stopReasonRaw = stopReason?.rawValue
        self.completedDate = completedDate
        self.elapsedSeconds = elapsedSeconds
        self.tomatoSpawned = tomatoSpawned
        self.pausedRemainingSeconds = pausedRemainingSeconds
    }
}

extension FocusSession {
    /// Typed view over `statusRaw`. Unknown raw strings fall back to `.running`.
    var status: SessionStatus {
        get { SessionStatus(rawValue: statusRaw) ?? .running }
        set { statusRaw = newValue.rawValue }
    }

    /// Typed view over `stopReasonRaw`. Unknown raw strings read as `nil`.
    var stopReason: StopReason? {
        get { stopReasonRaw.flatMap(StopReason.init(rawValue:)) }
        set { stopReasonRaw = newValue?.rawValue }
    }
}
