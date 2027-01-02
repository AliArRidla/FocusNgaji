//
//  SummaryTotalsDetailView.swift
//  FocusNgaji
//
//  Detail page for the summary's Totals card (#19, T-04; added Jan 2, 2027).
//  The references do not show this page, so it follows the same solid-card
//  language: the selected period's totals, the same values compared with the
//  previous period, and all-time totals from every finished session.
//

import SwiftUI

struct SummaryTotalsDetailView: View {
    let snapshot: SummarySnapshot
    let allTime: StatsSummary

    private var summary: StatsSummary { snapshot.summary }
    private var previous: StatsSummary { snapshot.previous }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            CardPanel(padding: 22) {
                VStack(alignment: .leading, spacing: 14) {
                    SummaryTotalsMetrics(summary: summary, period: snapshot.period)

                    if summary.sessionCount == 0 {
                        Text("No sessions in this period yet. Finish a session or add a manual entry from the calendar.")
                            .font(Typography.caption)
                            .foregroundStyle(Palette.inkSoft.color)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader("Compared with the previous \(periodWord)")

                CardPanel(padding: 22) {
                    VStack(alignment: .leading, spacing: 14) {
                        SummaryComparisonRow(
                            label: "Pomodoros",
                            value: "\(summary.goodTomatoes)",
                            previousValue: "\(previous.goodTomatoes)",
                            change: .count(from: previous.goodTomatoes, to: summary.goodTomatoes),
                            isPercent: false,
                            period: snapshot.period
                        )

                        SummaryRowDivider()

                        SummaryComparisonRow(
                            label: SummaryFormatting.abandonedTitle,
                            value: "\(summary.badTomatoes)",
                            previousValue: "\(previous.badTomatoes)",
                            change: .count(from: previous.badTomatoes, to: summary.badTomatoes),
                            isPercent: false,
                            period: snapshot.period
                        )

                        SummaryRowDivider()

                        SummaryComparisonRow(
                            label: "Focus time",
                            value: SummaryFormatting.compactDuration(forSeconds: summary.focusedSeconds),
                            previousValue: SummaryFormatting.compactDuration(forSeconds: previous.focusedSeconds),
                            change: .percent(from: previous.focusedSeconds, to: summary.focusedSeconds),
                            isPercent: true,
                            period: snapshot.period
                        )
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader("All Time")

                CardPanel(padding: 22) {
                    VStack(alignment: .leading, spacing: 14) {
                        SummaryDetailRow(
                            label: "Pomodoros",
                            value: "\(allTime.goodTomatoes)"
                        )

                        SummaryRowDivider()

                        SummaryDetailRow(
                            label: SummaryFormatting.abandonedTitle,
                            value: "\(allTime.badTomatoes)"
                        )

                        SummaryRowDivider()

                        SummaryDetailRow(
                            label: "Focus time",
                            value: SummaryFormatting.compactDuration(forSeconds: allTime.focusedSeconds)
                        )

                        SummaryRowDivider()

                        SummaryDetailRow(
                            label: "Sessions",
                            value: "\(allTime.sessionCount)"
                        )
                    }
                }
            }
        }
    }

    private var periodWord: String {
        SummaryFormatting.periodTitle(snapshot.period).lowercased()
    }
}
