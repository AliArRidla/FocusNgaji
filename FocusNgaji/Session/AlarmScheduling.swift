//
//  AlarmScheduling.swift
//  FocusNgaji
//
//  The alarm operations the session engine needs. `AlarmScheduler` is the
//  real AlarmKit implementation; tests use a fake (ARCHITECTURE.md §5).
//  Kept free of AlarmKit imports so it can be compiled and exercised without
//  the framework.
//

import Foundation

@MainActor
protocol AlarmScheduling: AnyObject {
    /// Called whenever AlarmKit reports which alarms still exist.
    var onAlarmUpdate: (@MainActor ([UUID]) -> Void)? { get set }

    /// Asks for AlarmKit authorization if it has not been decided yet.
    func ensureAuthorization() async throws -> Bool

    /// Schedules a countdown alarm tinted with the category colour.
    func schedule(
        alarmID: UUID,
        duration: TimeInterval,
        metadata: FocusAlarmMetadata,
        tintHex: String
    ) async throws

    /// Cancels a counting-down alarm; stops one that is already alerting.
    func cancelOrStop(id: UUID)

    /// Whether AlarmKit still knows about `id` (counting down or alerting).
    func isScheduled(id: UUID) -> Bool

    /// Ids of every alarm AlarmKit still holds.
    func allAlarmIDs() -> [UUID]

    /// Begins forwarding alarm list updates to `onAlarmUpdate`.
    func startObserving()
}
