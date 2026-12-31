//
//  TomatoPileProvider.swift
//  FocusNgaji
//
//  Which tomatoes the Home pile shows for today / week / month
//  (DECISIONS.md H-02, T-01, T-02, T-06; ARCHITECTURE.md §3, §6).
//
//  Tomatoes are derived, not stored: this provider turns finished sessions
//  into pile items with a good/bad kind and radius, and never touches
//  SpriteKit or SwiftData. There are only two tomato kinds — completed
//  sessions earn a good tomato, stopped or interrupted ones earn a bad tomato
//  (from five minutes up) — and the category never changes how a tomato
//  looks. The scene only draws what it is given, so the same logic feeds the
//  live pile, the previews, and the tests.
//

import CoreGraphics
import Foundation

/// One tomato in the Home pile, derived from a finished session.
struct PileTomato: Identifiable, Equatable, Sendable {
    /// The session that earned the tomato; also keeps scene nodes unique.
    let id: UUID
    /// The session's category, kept as context; it does not affect the artwork.
    let categoryID: UUID
    /// Which of the two tomato kinds was earned (never `.none`).
    let outcome: TomatoOutcome
    /// Physics radius in SpriteKit points (`TomatoSize`).
    let radius: CGFloat

    /// True for a stopped or interrupted session that still earned a tomato (T-02).
    var isBad: Bool { outcome == .bad }
}

enum TomatoPileProvider {
    /// Tomatoes visible in `range` containing `now`, oldest first.
    ///
    /// - Sessions are attributed by `completedDate ?? startDate`, the same
    ///   timestamp statistics use, so a manual entry lands on the day it
    ///   describes and a session that crosses midnight lands on the day it
    ///   finished.
    /// - Running sessions and sessions under five minutes that were stopped
    ///   earn nothing (`TomatoRules.outcome`), so they never appear.
    /// - Completed sessions are good tomatoes; stopped or interrupted ones
    ///   from five minutes up are bad tomatoes (T-01, T-02). Both are sized
    ///   from the planned duration (`TomatoSize`); stopwatch sessions get the
    ///   base size.
    static func tomatoes(
        in sessions: [FocusSession],
        range: PileRange,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [PileTomato] {
        guard let window = calendar.dateInterval(of: calendarComponent(for: range), for: now) else {
            return []
        }

        let visible = sessions
            .filter { session in
                guard TomatoRules.outcome(for: session) != .none else { return false }
                let timestamp = timestamp(for: session)
                return timestamp >= window.start && timestamp < window.end
            }
            .sorted { lhs, rhs in
                let left = timestamp(for: lhs)
                let right = timestamp(for: rhs)
                if left == right {
                    return lhs.sessionID.uuidString < rhs.sessionID.uuidString
                }
                return left < right
            }

        return visible.compactMap { makeTomato(for: $0) }
    }

    /// The single tomato a session earns, used when a session finishes while
    /// Home is open. Returns `nil` when the session earns no tomato.
    static func tomato(for session: FocusSession) -> PileTomato? {
        makeTomato(for: session)
    }

    // MARK: - Helpers

    private static func makeTomato(for session: FocusSession) -> PileTomato? {
        let outcome = TomatoRules.outcome(for: session)
        guard outcome != .none else { return nil }

        return PileTomato(
            id: session.sessionID,
            categoryID: session.categoryID,
            outcome: outcome,
            radius: TomatoSize.radius(forMinutes: session.plannedMinutes)
        )
    }

    private static func timestamp(for session: FocusSession) -> Date {
        session.completedDate ?? session.startDate
    }

    private static func calendarComponent(for range: PileRange) -> Calendar.Component {
        switch range {
        case .today: return .day
        case .week: return .weekOfYear
        case .month: return .month
        }
    }
}
