//
//  FocusEndIntent.swift
//  FocusNgaji
//
//  The "End" button in the alarm Live Activity (DECISIONS.md S-06).
//  A LiveActivityIntent runs in the app's process, so it can reach AlarmKit
//  and UserDefaults directly. The widget extension compiles this file too
//  because that is where the button is declared.
//

import AppIntents
import AlarmKit
import Foundation

/// Ends a running session from the alarm Live Activity.
///
/// Cancels (or stops, if already alerting) the session's alarm and leaves a
/// `FocusEndSignal` for `FocusSessionController`, which then marks the session
/// `stopped` / `userStopped` at the tap time (T-07).
struct EndFocusIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "End Focus"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Session")
    var sessionID: String

    init() {}

    init(sessionID: UUID) {
        self.sessionID = sessionID.uuidString
    }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: sessionID) else { return .result() }

        let manager = AlarmManager.shared
        let alarms = (try? manager.alarms) ?? []
        if let alarm = alarms.first(where: { $0.id == id }) {
            if alarm.state == .alerting {
                try? manager.stop(id: id)
            } else {
                try? manager.cancel(id: id)
            }
        } else {
            try? manager.cancel(id: id)
        }

        FocusEndSignal.record(sessionID: id)
        return .result()
    }
}
