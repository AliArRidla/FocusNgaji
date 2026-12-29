//
//  TomatoPileProvider.swift
//  FocusNgaji
//
//  Which tomatoes the Home pile shows for today / week / month
//  (DECISIONS.md H-02, T-01, T-02, T-06; ARCHITECTURE.md §3, §6).
//
//  Tomatoes are derived, not stored: this provider turns finished sessions
//  into pile items with a resolved colour and radius, and never touches
//  SpriteKit or SwiftData. The scene only draws what it is given, so the same
//  logic feeds the live pile, the previews, and the tests.
//

import CoreGraphics
import Foundation

/// One tomato in the Home pile, derived from a finished session.
struct PileTomato: Identifiable, Equatable, Sendable {
    /// The session that earned the tomato; also keeps scene nodes unique.
    let id: UUID
    let categoryID: UUID
    /// Resolved fill: the category colour for full tomatoes, yellow for partial ones.
    let colorHex: String
    /// Physics radius in SpriteKit points (`TomatoSize`).
    let radius: CGFloat
    /// True for a stopped or interrupted session that still earned a tomato (T-02).
    let isYellow: Bool
}

enum TomatoPileProvider {
    /// Fallback fill when a session's category is no longer in the store.
    static let fallbackColorHex = "#EE7D2B"
    /// Fill for a yellow tomato: a stopped or interrupted session of at least
    /// five minutes (T-02, T-07). Deliberately not a category colour.
    static let yellowColorHex = "#E9B44C"

    /// Tomatoes visible in `range` containing `now`, oldest first.
    ///
    /// - Sessions are attributed by `completedDate ?? startDate`, the same
    ///   timestamp statistics use, so a manual entry lands on the day it
    ///   describes and a session that crosses midnight lands on the day it
    ///   finished.
    /// - Running sessions and sessions under five minutes that were stopped
    ///   earn nothing (`TomatoRules.outcome`), so they never appear.
    /// - Full tomatoes use the session category's colour; partial ones are
    ///   always yellow regardless of category (T-02). Both are sized from the
    ///   planned duration (`TomatoSize`); stopwatch sessions get the base size.
    static func tomatoes(
        in sessions: [FocusSession],
        categories: [FocusCategory],
        range: PileRange,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [PileTomato] {
        guard let window = calendar.dateInterval(of: calendarComponent(for: range), for: now) else {
            return []
        }

        let colors = Dictionary(
            categories.map { ($0.id, $0.colorHex) },
            uniquingKeysWith: { _, latest in latest }
        )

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

        return visible.compactMap { session in
            makeTomato(for: session, colorForCategory: { colors[$0] })
        }
    }

    /// The single tomato a session earns, used when a session finishes while
    /// Home is open. Returns `nil` when the session earns no tomato.
    static func tomato(
        for session: FocusSession,
        categories: [FocusCategory]
    ) -> PileTomato? {
        makeTomato(for: session) { categoryID in
            categories.first { $0.id == categoryID }?.colorHex
        }
    }

    // MARK: - Helpers

    private static func makeTomato(
        for session: FocusSession,
        colorForCategory: (UUID) -> String?
    ) -> PileTomato? {
        let outcome = TomatoRules.outcome(for: session)
        guard outcome != .none else { return nil }

        let isYellow = outcome == .partial
        let colorHex = isYellow
            ? yellowColorHex
            : (colorForCategory(session.categoryID) ?? fallbackColorHex)

        return PileTomato(
            id: session.sessionID,
            categoryID: session.categoryID,
            colorHex: colorHex,
            radius: TomatoSize.radius(forMinutes: session.plannedMinutes),
            isYellow: isYellow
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
