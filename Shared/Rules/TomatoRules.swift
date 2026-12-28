//
//  TomatoRules.swift
//  FocusNgaji
//
//  Which tomato a session earns (DECISIONS.md T-01, T-02, T-03, T-07).
//
//  Pure decision logic: it reads a session and returns an outcome. It never
//  writes to the store and never touches the tomato scene — awarding and
//  spawning stay with the session engine.
//

import Foundation

/// What a session is worth in the tomato pile.
enum TomatoOutcome: Equatable, Sendable {
    /// One full tomato in the session's category colour (T-01).
    case full
    /// A yellow tomato: the session ran long enough to be worth something (T-02).
    case partial
    /// Nothing awarded (T-02: under five minutes, or still running).
    case none
}

enum TomatoRules {
    /// A session that did not finish on its own earns a yellow tomato only
    /// from five minutes of focused time upwards (T-02).
    static let yellowThresholdSeconds = 5 * 60

    /// The tomato a session is worth, decided from its recorded status and
    /// elapsed time.
    ///
    /// - `completed` → `.full`, whatever the length. Manual entries are stored
    ///   as completed, so they count too (T-06).
    /// - `stopped` or `interrupted` with at least `yellowThresholdSeconds`
    ///   focused → `.partial`; shorter → `.none`.
    /// - `running` → `.none`; the outcome is decided when the session ends.
    ///
    /// Elapsed time is recorded either way (T-03) — this only decides the
    /// tomato. It also settles O-01: a stopwatch can only ever be stopped, so
    /// it earns a yellow tomato from five minutes up and never a full one.
    static func outcome(for session: FocusSession) -> TomatoOutcome {
        switch session.status {
        case .completed:
            return .full
        case .stopped, .interrupted:
            return session.elapsedSeconds >= yellowThresholdSeconds ? .partial : .none
        case .running:
            return .none
        }
    }

    /// Whether the session is worth any tomato at all.
    static func awardsTomato(_ session: FocusSession) -> Bool {
        outcome(for: session) != .none
    }

    /// Whether the tomato should be yellow rather than the category colour.
    static func isYellow(_ session: FocusSession) -> Bool {
        outcome(for: session) == .partial
    }
}
