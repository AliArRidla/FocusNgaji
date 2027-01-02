//
//  SummaryPomodoroDetailView.swift
//  FocusNgaji
//
//  Detail page for the summary's Pomodoro Details card (#19, T-01, T-02,
//  T-04; added Jan 2, 2027). Shows the same period good/bad metrics with
//  their deltas and the tomato pile, then every counted session in the
//  period (newest first, respecting the category filter). Tapping a session
//  opens the existing `SessionDetailView` sheet, matching the calendar.
//

import SwiftData
import SwiftUI

struct SummaryPomodoroDetailView: View {
    let snapshot: SummarySnapshot
    let sessions: [FocusSession]
    let categories: [FocusCategory]
    let anchorDate: Date
    let selectedCategoryName: String?

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    @State private var selectedSession: WeekSession?

    private var categoriesByID: [UUID: FocusCategory] {
        Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    var body: some View {
        let listed = SummaryCalculator.sessions(
            in: sessions,
            period: snapshot.period,
            containing: anchorDate,
            filterCategoryID: snapshot.categoryFilterID,
            calendar: calendar
        )

        VStack(alignment: .leading, spacing: 20) {
            CardPanel(padding: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    SummaryPomodoroMetrics(snapshot: snapshot)
                        .padding(.horizontal, 22)
                        .padding(.top, 22)

                    SummaryTomatoPile(height: 106)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(
                    "Sessions",
                    subtitle: SummaryFormatting.sessionCountText(listed.count)
                )

                if listed.isEmpty {
                    CardPanel(padding: 22) {
                        SummaryEmptyState(
                            systemImage: "checklist",
                            message: SummaryFormatting.emptySessionsMessage(
                                selectedCategoryName: selectedCategoryName,
                                period: snapshot.period
                            )
                        )
                    }
                } else {
                    CardPanel(padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(listed.enumerated()), id: \.element.sessionID) { index, session in
                                if index > 0 {
                                    SummaryRowDivider()
                                        .padding(.leading, 62)
                                }

                                Button {
                                    selectedSession = WeekSession(session: session)
                                } label: {
                                    sessionRow(session)
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint(Text("Opens session details"))
                            }
                        }
                    }
                }
            }
        }
        .sheet(item: $selectedSession) { session in
            SessionDetailView(
                session: session,
                category: categoriesByID[session.block.categoryID]
            )
            .presentationDetents([.fraction(0.72), .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Palette.canvas.color)
        }
    }

    // MARK: - Row

    private func sessionRow(_ session: FocusSession) -> some View {
        let outcome = TomatoRules.outcome(for: session)
        let categoryName = categoriesByID[session.categoryID]?.name ?? SummaryCalculator.uncategorisedName
        let timestamp = session.completedDate ?? session.startDate
        let dateText = CalendarFormatting.shortDay(
            for: timestamp,
            calendar: calendar,
            locale: locale
        )
        let end = session.completedDate
            ?? session.endDate
            ?? session.startDate.addingTimeInterval(TimeInterval(max(0, session.elapsedSeconds)))
        let timeText = CalendarFormatting.timeRange(
            from: session.startDate,
            to: max(end, session.startDate),
            calendar: calendar,
            locale: locale
        )

        return HStack(alignment: .center, spacing: 12) {
            Group {
                if outcome == .none {
                    TomatoDot(outcome: .none)
                } else {
                    TomatoGlyph(outcome: outcome, diameter: 26)
                }
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(categoryName)
                    .font(Typography.bodyEmphasis)
                    .foregroundStyle(Palette.ink.color)
                    .lineLimit(1)

                Text("\(dateText) · \(timeText)")
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(SummaryFormatting.compactDuration(forSeconds: session.elapsedSeconds))
                    .font(Typography.bodyEmphasis)
                    .foregroundStyle(Palette.ink.color)
                    .monospacedDigit()

                Text(CalendarFormatting.statusLabel(for: session.status))
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
