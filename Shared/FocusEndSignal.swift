//
//  FocusEndSignal.swift
//  FocusNgaji
//
//  Hand-off from the Live Activity's End button to `FocusSessionController`
//  (DECISIONS.md S-06, T-07). The intent records the session id and the moment
//  End was tapped in `UserDefaults`; the controller consumes the signal and
//  turns the session into a stop (`stopped` / `userStopped`) rather than an
//  interruption, recording focused time up to the tap.
//
//  Foundation-only so both the app, the widget extension, and the engine
//  tests share the exact same keys and logic.
//

import Foundation

enum FocusEndSignal {
    nonisolated static let sessionIDKey = "focusngaji.endRequestedSessionID"
    nonisolated static let requestedAtKey = "focusngaji.endRequestedAt"

    /// Records that the user ended `sessionID` from the Live Activity.
    nonisolated static func record(
        sessionID: UUID,
        at date: Date = Date(),
        in defaults: UserDefaults = .standard
    ) {
        defaults.set(sessionID.uuidString, forKey: sessionIDKey)
        defaults.set(date, forKey: requestedAtKey)
    }

    /// Whether an end request for `sessionID` is waiting.
    nonisolated static func isPending(
        for sessionID: UUID,
        in defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.string(forKey: sessionIDKey) == sessionID.uuidString
    }

    /// Reads and clears the end request for `sessionID`.
    ///
    /// - Parameters:
    ///   - sessionID: The session the engine is ending.
    ///   - fallback: Time to use when the signal exists without a timestamp.
    ///   - defaults: Store holding the signal.
    /// - Returns: When End was tapped, or `nil` when no request for this
    ///   session is pending (a signal for another session is left untouched).
    nonisolated static func consume(
        for sessionID: UUID,
        fallback: Date,
        in defaults: UserDefaults = .standard
    ) -> Date? {
        guard isPending(for: sessionID, in: defaults) else { return nil }
        let recordedAt = defaults.object(forKey: requestedAtKey) as? Date
        defaults.removeObject(forKey: sessionIDKey)
        defaults.removeObject(forKey: requestedAtKey)
        return recordedAt ?? fallback
    }
}
