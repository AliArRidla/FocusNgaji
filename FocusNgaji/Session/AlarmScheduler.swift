//
//  AlarmScheduler.swift
//  FocusNgaji
//
//  Thin AlarmKit wrapper (adapted from Dzikr Tracking). All AlarmKit details
//  stay behind `AlarmScheduling` so `FocusSessionController` can be exercised
//  in unit tests with a fake scheduler (ARCHITECTURE.md §5).
//
//  v1 has no pause (DECISIONS.md S-06): the countdown carries no pause button
//  and no paused presentation.
//

import AlarmKit
import Foundation
import SwiftUI

@MainActor
final class AlarmScheduler: AlarmScheduling {
    private let manager = AlarmManager.shared
    private var updatesTask: Task<Void, Never>?

    var onAlarmUpdate: (@MainActor ([UUID]) -> Void)?

    var authorizationState: AlarmManager.AuthorizationState {
        manager.authorizationState
    }

    func ensureAuthorization() async throws -> Bool {
        switch manager.authorizationState {
        case .authorized:
            return true
        case .denied:
            return false
        case .notDetermined:
            return try await manager.requestAuthorization() == .authorized
        @unknown default:
            return false
        }
    }

    func schedule(
        alarmID: UUID,
        duration: TimeInterval,
        metadata: FocusAlarmMetadata,
        tintHex: String
    ) async throws {
        // No pause (S-06): no pauseButton, no Paused presentation.
        let alert = AlarmPresentation.Alert(title: "Focus complete")
        let countdown = AlarmPresentation.Countdown(title: "Focusing")
        let presentation = AlarmPresentation(alert: alert, countdown: countdown)

        let tint = Color(hex: tintHex) ?? Palette.tomato.color
        let attributes = AlarmAttributes(
            presentation: presentation,
            metadata: metadata,
            tintColor: tint
        )

        let configuration = AlarmManager.AlarmConfiguration(
            countdownDuration: Alarm.CountdownDuration(preAlert: duration, postAlert: nil),
            attributes: attributes
        )

        _ = try await manager.schedule(id: alarmID, configuration: configuration)
    }

    func cancelOrStop(id: UUID) {
        let alarms = try? manager.alarms
        if let alarm = alarms?.first(where: { $0.id == id }) {
            if alarm.state == .alerting {
                try? manager.stop(id: id)
            } else {
                try? manager.cancel(id: id)
            }
        } else {
            try? manager.cancel(id: id)
        }
    }

    func isScheduled(id: UUID) -> Bool {
        guard let alarms = try? manager.alarms else { return false }
        return alarms.contains { $0.id == id }
    }

    func allAlarmIDs() -> [UUID] {
        guard let alarms = try? manager.alarms else { return [] }
        return alarms.map(\.id)
    }

    func startObserving() {
        updatesTask?.cancel()
        updatesTask = Task { [weak self] in
            guard let manager = self?.manager else { return }
            for await alarms in manager.alarmUpdates {
                guard let self else { break }
                self.onAlarmUpdate?(alarms.map(\.id))
            }
        }
    }
}
