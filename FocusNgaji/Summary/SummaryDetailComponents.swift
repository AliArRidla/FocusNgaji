//
//  SummaryDetailComponents.swift
//  FocusNgaji
//
//  Small shared pieces for the summary detail pages (#19, T-04): a plain
//  label/value row, a comparison row (current value, previous value, and
//  delta badge), a hairline row divider, and a bridge from a stored
//  `FocusSession` to the `WeekSession` the session detail sheet expects so a
//  row in Pomodoro Details opens the same sheet as the calendar.
//

import SwiftUI

// MARK: - Rows

/// Label on the left, bold value on the right, with an optional supporting
/// caption under the label (e.g. "Previous: 2").
struct SummaryDetailRow: View {
    let label: String
    let value: String
    var caption: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label)
                    .font(Typography.bodyEmphasis)
                    .foregroundStyle(Palette.ink.color)
                if let caption {
                    Text(caption)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                }
            }

            Spacer(minLength: 8)

            Text(value)
                .font(Typography.bodyEmphasis)
                .foregroundStyle(Palette.ink.color)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One row of the "compared with the previous period" card: the current
/// value and a delta badge on the right, the previous value under the label.
struct SummaryComparisonRow: View {
    let label: String
    let value: String
    let previousValue: String
    let change: SummaryChange
    let isPercent: Bool
    let period: StatsPeriod

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label)
                    .font(Typography.bodyEmphasis)
                    .foregroundStyle(Palette.ink.color)
                Text("Previous: \(previousValue)")
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(value)
                    .font(Typography.bodyEmphasis)
                    .foregroundStyle(Palette.ink.color)
                    .monospacedDigit()
                SummaryDeltaBadge(change: change, isPercent: isPercent, period: period)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Full-width hairline divider between rows inside a `CardPanel(padding: 0)`.
struct SummaryRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(Palette.line.color)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

// MARK: - Session bridge

extension WeekSession {
    /// Builds the calendar-style session for the session detail sheet from a
    /// stored `FocusSession`, using the same end/focused-time rules as
    /// `TimelineBuilder` (running sessions are never shown here).
    init(session: FocusSession) {
        let start = session.startDate
        let rawEnd = session.completedDate
            ?? session.endDate
            ?? start.addingTimeInterval(TimeInterval(max(0, session.elapsedSeconds)))
        let block = TimelineBlock(
            sessionID: session.sessionID,
            categoryID: session.categoryID,
            start: start,
            end: max(rawEnd, start),
            focusedSeconds: max(0, session.elapsedSeconds),
            isManual: session.isManual
        )
        self.init(
            block: block,
            status: session.status,
            outcome: TomatoRules.outcome(for: session),
            plannedMinutes: session.plannedMinutes
        )
    }
}
