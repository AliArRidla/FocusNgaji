//
//  TomatoRules.swift
//  FocusNgaji
//
//  Which tomato a session earns (DECISIONS.md T-01, T-02, T-03, T-07).
//  There are only two tomato kinds, good and bad, and they depend on how the
//  session ended — never on its category. Pure decision logic: it reads a
//  session and returns an outcome. It never writes to the store and never
//  touches the tomato scene — awarding and spawning stay with the session
//  engine.
//

import Foundation

/// What a session is worth in the tomato pile.
enum TomatoOutcome: Equatable, Sendable {
    /// One good tomato (the smiling tomato artwork) for a completed session,
    /// whatever its category and length (T-01).
    case good
    /// One bad tomato (the sad tomato artwork) for a stopped or interrupted
    /// session that ran long enough to be worth something (T-02).
    case bad
    /// Nothing awarded (T-02: under five minutes, or still running).
    case none
}

enum TomatoRules {
    /// A session that did not finish on its own earns a bad tomato only from
    /// five minutes of focused time upwards (T-02).
    static let badThresholdSeconds = 5 * 60

    /// The tomato a session is worth, decided from its recorded status and
    /// elapsed time. The same mapping applies to every category.
    ///
    /// - `completed` → `.good`, whatever the length. Manual entries are stored
    ///   as completed, so they count too (T-06).
    /// - `stopped` or `interrupted` with at least `badThresholdSeconds`
    ///   focused → `.bad`; shorter → `.none`.
    /// - `running` → `.none`; the outcome is decided when the session ends.
    ///
    /// Elapsed time is recorded either way (T-03) — this only decides the
    /// tomato. It also settles O-01: a stopwatch can only ever be stopped, so
    /// it earns a bad tomato from five minutes up and never a good one.
    static func outcome(for session: FocusSession) -> TomatoOutcome {
        switch session.status {
        case .completed:
            return .good
        case .stopped, .interrupted:
            return session.elapsedSeconds >= badThresholdSeconds ? .bad : .none
        case .running:
            return .none
        }
    }

    /// Whether the session is worth any tomato at all.
    static func awardsTomato(_ session: FocusSession) -> Bool {
        outcome(for: session) != .none
    }

    /// Whether the tomato is a bad one (a stopped or interrupted session).
    static func isBad(_ session: FocusSession) -> Bool {
        outcome(for: session) == .bad
    }
}
