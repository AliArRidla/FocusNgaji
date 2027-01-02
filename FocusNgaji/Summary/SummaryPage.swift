//
//  SummaryPage.swift
//  FocusNgaji
//
//  Summary page, revealed by swiping up from Home (H-05, #19, T-04),
//  restyled Jan 2, 2027 to match the owner's summary references 1:1:
//
//  - Pinned header row only: the back circle (`chevron.up`, H-06), the
//    "Day" period pill, and the "All Tags" filter pill. The "Summary" title
//    and date line scroll with the content (no "BETA" pill, no paywall).
//  - Totals card: "Total Pomodoros" beside "Total Focus".
//  - Pomodoro Details: "Today's Pomos" beside "Abandoned" with count deltas
//    against the previous period, over the decorative good/bad tomato pile.
//    There are only two tomato kinds, good and bad, never tinted by category
//    (T-01, T-02).
//  - Focus Distribution: "Today's Focus" beside "7-Day Avg" (percentage
//    deltas), then one row per category with its share bar, compact
//    duration, and per-category good/bad tomato counts.
//  - Focus Hours: the same metric header over the hourly/bucket stacked bar
//    chart, followed by the full-width "Show All" pill.
//  - Gentle Streak: consecutive days with at least one completed session in
//    any category, with non-punitive copy.
//
//  Every card is a button that opens its own full-screen detail page through
//  `SummaryDetailRoute`; "Show All" opens the Focus Hours detail. Surfaces
//  are solid fills on the flat `canvas` (V-08, V-10 revised). The page paints
//  the canvas itself only when used outside the pager (`pagerDrawsBackdrop`
//  is false, e.g. previews); inside `PagerCanvas` the pager's shared backdrop
//  shows through.
//

import SwiftData
import SwiftUI

struct SummaryPage: View {
    let onBack: () -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.pagerDrawsBackdrop) private var pagerDrawsBackdrop

    @Query(sort: \FocusCategory.sortOrder) private var categories: [FocusCategory]
    @Query(sort: \FocusSession.startDate, order: .reverse) private var sessions: [FocusSession]

    @State private var period: StatsPeriod = .day
    @State private var anchorDate = Date()
    @State private var filterCategoryID: UUID?
    @State private var detailRoute: SummaryDetailRoute?

    var body: some View {
        let now = Date()
        let snapshot = SummaryCalculator.snapshot(
            sessions: sessions,
            categories: categories,
            period: period,
            containing: anchorDate,
            filterCategoryID: filterCategoryID,
            now: now,
            calendar: calendar
        )

        ZStack {
            if !pagerDrawsBackdrop {
                ScreenBackground(style: .canvas)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    titleBlock(snapshot, now: now)
                    totalsCard(snapshot)
                    pomodoroDetailsSection(snapshot)
                    distributionSection(snapshot)
                    hoursSection(snapshot)
                    streakSection(snapshot)
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .pinnedHeader {
                topControls
            }
        }
        .accessibilityAction(.escape, onBack)
        .fullScreenCover(item: $detailRoute) { route in
            SummaryDetailView(
                route: route,
                period: period,
                anchorDate: anchorDate,
                filterCategoryID: filterCategoryID
            )
        }
    }

    // MARK: - Pinned header row

    private var topControls: some View {
        HStack(spacing: 10) {
            CircleIconButton(
                systemImage: "chevron.up",
                accessibilityLabel: "Back to Home",
                action: onBack
            )

            Spacer(minLength: 8)

            periodMenu
            filterMenu
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private var periodMenu: some View {
        Menu {
            Picker("Period", selection: $period) {
                ForEach(StatsPeriod.allCases, id: \.self) { option in
                    Text(SummaryFormatting.periodTitle(option)).tag(option)
                }
            }
            Divider()
            Button(jumpTitle) {
                anchorDate = Date()
            }
        } label: {
            pillLabel(title: SummaryFormatting.periodTitle(period))
        }
        .accessibilityLabel(Text("Period"))
        .accessibilityValue(Text(SummaryFormatting.periodTitle(period)))
    }

    private var filterMenu: some View {
        Menu {
            Picker("Category", selection: $filterCategoryID) {
                Text(SummaryFormatting.allTagsTitle).tag(UUID?.none)
                ForEach(categories) { category in
                    Text(category.name).tag(Optional(category.id))
                }
            }
            if filterCategoryID != nil {
                Divider()
                Button("Clear filter") {
                    filterCategoryID = nil
                }
            }
        } label: {
            pillLabel(title: selectedCategoryName ?? SummaryFormatting.allTagsTitle)
        }
        .accessibilityLabel(Text("Category filter"))
        .accessibilityValue(Text(selectedCategoryName ?? SummaryFormatting.allTagsTitle))
    }

    private func pillLabel(title: String) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Image(systemName: "chevron.down")
                .font(.system(size: 11, weight: .bold))
        }
        .foregroundStyle(Palette.ink.color)
        .padding(.horizontal, 14)
        .frame(height: 40)
        .solidFill(in: Capsule(), fill: Palette.pill.color)
        .contentShape(Capsule())
    }

    // MARK: - Scrolling title block

    private func titleBlock(_ snapshot: SummarySnapshot, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Summary")
                .font(Typography.screenTitle)
                .foregroundStyle(Palette.ink.color)
                .accessibilityAddTraits(.isHeader)

            HStack(spacing: 2) {
                Text(SummaryFormatting.subtitle(
                    period: period,
                    periodStart: snapshot.periodStart,
                    now: now,
                    calendar: calendar,
                    locale: locale
                ))
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(Palette.inkSoft.color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

                stepButton(
                    systemImage: "chevron.left",
                    accessibilityLabel: "Previous \(SummaryFormatting.periodTitle(period).lowercased())",
                    isEnabled: true
                ) {
                    shiftPeriod(by: -1)
                }

                stepButton(
                    systemImage: "chevron.right",
                    accessibilityLabel: "Next \(SummaryFormatting.periodTitle(period).lowercased())",
                    isEnabled: snapshot.canGoForward
                ) {
                    shiftPeriod(by: 1)
                }

                Spacer(minLength: 0)
            }
        }
        .padding(.leading, 2)
    }

    private func stepButton(
        systemImage: String,
        accessibilityLabel: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Palette.ink.color)
                .frame(width: 28, height: 28)
                .solidFill(in: Circle(), fill: Palette.pill.color)
                .frame(width: 38, height: 38)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
        .accessibilityLabel(Text(accessibilityLabel))
    }

    private var jumpTitle: String {
        switch period {
        case .day: return "Today"
        case .week: return "This week"
        case .month: return "This month"
        case .year: return "This year"
        }
    }

    private func shiftPeriod(by step: Int) {
        let shifted = calendar.date(byAdding: period.calendarComponent, value: step, to: anchorDate) ?? anchorDate
        anchorDate = StatsCalculator.periodStart(period, for: shifted, calendar: calendar)
    }

    // MARK: - Totals card

    private func totalsCard(_ snapshot: SummarySnapshot) -> some View {
        SummaryCardButton(hint: "Opens totals details") {
            detailRoute = .totals
        } content: {
            SummaryTotalsMetrics(summary: snapshot.summary, period: period)
                .padding(.horizontal, 22)
                .padding(.vertical, 20)
        }
    }

    // MARK: - Pomodoro Details

    private func pomodoroDetailsSection(_ snapshot: SummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(SummaryFormatting.pomodoroDetailsTitle)

            SummaryCardButton(hint: "Opens pomodoro details") {
                detailRoute = .pomodoros
            } content: {
                VStack(alignment: .leading, spacing: 14) {
                    SummaryPomodoroMetrics(snapshot: snapshot)
                        .padding(.horizontal, 22)
                        .padding(.top, 22)

                    SummaryTomatoPile(height: 106)
                }
            }
        }
    }

    // MARK: - Focus Distribution

    private func distributionSection(_ snapshot: SummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(SummaryFormatting.focusDistributionTitle)

            SummaryCardButton(hint: "Opens focus distribution details") {
                detailRoute = .distribution
            } content: {
                VStack(alignment: .leading, spacing: 18) {
                    SummaryMetricsHeader(snapshot: snapshot)

                    if snapshot.hasFocus {
                        VStack(spacing: 14) {
                            ForEach(snapshot.categories) { row in
                                SummaryCategoryRow(row: row)
                            }
                        }
                    } else {
                        SummaryEmptyState(
                            systemImage: "chart.bar.xaxis",
                            message: SummaryFormatting.emptyFocusMessage(
                                selectedCategoryName: selectedCategoryName,
                                period: period
                            )
                        )
                    }
                }
                .padding(22)
            }
        }
    }

    // MARK: - Focus Hours

    private func hoursSection(_ snapshot: SummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(SummaryFormatting.focusHoursTitle)

            SummaryCardButton(hint: "Opens focus hours details") {
                detailRoute = .hours
            } content: {
                VStack(alignment: .leading, spacing: 18) {
                    SummaryMetricsHeader(snapshot: snapshot)

                    if snapshot.hasFocus {
                        SummaryFocusChart(
                            points: snapshot.chartPoints,
                            buckets: snapshot.chartBuckets,
                            categories: snapshot.categories,
                            period: period
                        )
                    } else {
                        SummaryEmptyState(
                            systemImage: "chart.bar.xaxis",
                            message: SummaryFormatting.emptyFocusMessage(
                                selectedCategoryName: selectedCategoryName,
                                period: period
                            )
                        )
                    }
                }
                .padding(22)
            }

            PillButton(SummaryFormatting.showAllTitle, expands: true) {
                detailRoute = .hours
            }
        }
    }

    // MARK: - Gentle Streak

    private func streakSection(_ snapshot: SummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(SummaryFormatting.gentleStreakTitle)

            SummaryCardButton(hint: "Opens gentle streak details") {
                detailRoute = .streak
            } content: {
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
                                MetricSegment(
                                    text: SummaryFormatting.streakValue(snapshot.streak),
                                    isUnit: false
                                ),
                                MetricSegment(
                                    text: SummaryFormatting.streakUnit(snapshot.streak),
                                    isUnit: true
                                ),
                            ]
                        )

                        Text(SummaryFormatting.streakMessage(
                            streak: snapshot.streak,
                            countsToday: snapshot.countsToday
                        ))
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(22)
            }
        }
    }

    // MARK: - Helpers

    private var selectedCategoryName: String? {
        guard let filterCategoryID else { return nil }
        return categories.first { $0.id == filterCategoryID }?.name ?? SummaryCalculator.uncategorisedName
    }
}

#if DEBUG
#Preview("Summary — light") {
    SummaryPage(onBack: {})
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.light)
}

#Preview("Summary — dark") {
    SummaryPage(onBack: {})
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.dark)
}
#endif
