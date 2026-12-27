//
//  SessionStatus.swift
//  FocusNgaji
//
//  Created by Ali on 26/12/26.
//

import Foundation

/// Lifecycle state of a `FocusSession`.
///
/// Persisted as `FocusSession.statusRaw`; use the typed `status` accessor on
/// the model rather than reading the raw string directly.
enum SessionStatus: String, Codable, Sendable, CaseIterable {
    /// Timer is counting down (or stopwatch is running); the session is live.
    case running
    /// Timer reached zero or an alarm fired; the session finished in full.
    case completed
    /// The user stopped the session before it finished.
    case stopped
    /// The session was cut short by the system (e.g. the alarm was cancelled
    /// or the app was relaunched and the alarm no longer exists).
    case interrupted
}

/// Why a session left the `running` state.
///
/// Persisted as `FocusSession.stopReasonRaw`; `nil` while a session is still
/// running. Use the typed `stopReason` accessor on the model.
enum StopReason: String, Codable, Sendable, CaseIterable {
    /// Countdown reached zero (or a stopwatch was stopped by the user; O-01).
    case timeUp
    /// The user ended the session early.
    case userStopped
    /// The system ended the session (see `SessionStatus.interrupted`).
    case interrupted
}
