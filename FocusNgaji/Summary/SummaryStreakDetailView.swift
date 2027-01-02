//
//  SummaryStreakDetailView.swift
//  FocusNgaji
//
//  Detail page for the summary's Gentle Streak card (#19, T-04, T-06; added
//  Jan 2, 2027). Shows the current gentle streak, the supportive explanation
//  of how days are counted (never losing/breaking language), and a 14-day
//  activity grid built from `SummaryCalculator.recentActivity`, ending today.
//  Completed-session days are tomato-filled; rest days are quiet `pill` dots.
//

import SwiftUI

struct SummaryStreakDetailView: View {
    let sessions: [FocusSession]
    let now: Date

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    private let dayColumns = Array(
        repeating: GridItem(.flexible(), spacing: 6),
        count: 7
    )

    private var streak: Int {
        StreakCalculator.streak(asOf: now, sessions: sessions, calendar: calendar)
    }

    private var countsToday: Bool {
        StreakCalculator.hasCompletedSession(on: now, sessions: sessions, calendar: calendar)
    }

    private var recentDays: [SummaryCalculator.StreakDay] {
        SummaryCalculator.recentActivity(
            sessions: sessions,
            endingOn: now,
            days: 14,
            calendar: calendar
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            CardPanel(padding: 22) {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Palette.tomato.color)
                        .frame(width: 46, height: 46)
                        .solidFill(in: Circle(), fill: Palette.pill.color)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 6) {
                        MetricTile(
                            "Current Streak",
                            segments: [
                                MetricSegment(text: SummaryFormatting.streakValue(streak), isUnit: false),
                                MetricSegment(text: SummaryFormatting.streakUnit(streak), isUnit: true),
                            ]
                        )

                        Text(SummaryFormatting.streakMessage(streak: streak, countsToday: countsToday))
                            .font(Typography.callout)
                            .foregroundStyle(Palette.inkSoft.color)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            CardPanel(padding: 22) {
                Text(SummaryFormatting.streakExplanation)
                    .font(Typography.callout)
                    .foregroundStyle(Palette.inkSoft.color)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
            }

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader("Last 14 Days")

                CardPanel(padding: 18) {
                    VStack(alignment: .leading, spacing: 16) {
                        LazyVGrid(columns: dayColumns, spacing: 10) {
                            ForEach(recentDays) { day in
                                dayCell(day)
                            }
                        }

                        HStack(spacing: 18) {
                            legendDot(filled: true, text: SummaryFormatting.streakCompletedLegend)
                            legendDot(filled: false, text: SummaryFormatting.streakRestLegend)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Pieces

    private func dayCell(_ day: SummaryCalculator.StreakDay) -> some View {
        let isToday = calendar.isDate(day.date, inSameDayAs: now)
        let weekday = CalendarFormatting.narrowWeekday(
            for: day.date,
            calendar: calendar,
            locale: locale
        )
        let dateText = CalendarFormatting.shortDay(
            for: day.date,
            calendar: calendar,
            locale: locale
        )

        return VStack(spacing: 5) {
            Text(weekday)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.inkSoft.color)
                .lineLimit(1)

            Circle()
                .fill(day.hasCompletedSession ? Palette.tomato.color : Palette.pill.color)
                .frame(width: 24, height: 24)
                .overlay {
                    if isToday {
                        Circle()
                            .strokeBorder(Palette.ink.color.opacity(0.55), lineWidth: 1.5)
                    }
                }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SummaryFormatting.streakDayAccessibilityLabel(
            dateText: dateText,
            hasCompletedSession: day.hasCompletedSession
        )))
        .accessibilityAddTraits(isToday ? [.isSelected] : [])
    }

    private func legendDot(filled: Bool, text: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(filled ? Palette.tomato.color : Palette.pill.color)
                .frame(width: 12, height: 12)
                .accessibilityHidden(true)

            Text(text)
                .font(Typography.caption)
                .foregroundStyle(Palette.inkSoft.color)
        }
        .accessibilityElement(children: .combine)
    }
}
