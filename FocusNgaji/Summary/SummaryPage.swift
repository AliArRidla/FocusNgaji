//
//  SummaryPage.swift
//  FocusNgaji
//
//  Summary page, revealed by swiping up from Home (H-05, #19, T-04): a pinned
//  Liquid Glass header with the back arrow (H-06), a Day / Week / Month / Year
//  menu, an All categories filter, the "Summary" title and a date line with
//  previous/next period chevrons. Below it scrolls:
//
//  1. Total tomatoes and total focus for the period.
//  2. Tomato details: good and bad tomatoes with deltas against the previous
//     period, plus a decorative pile of the good/bad artwork. There are only
//     two tomato kinds and they are never split by category (T-01, T-02).
//  3. Gentle streak: consecutive days with at least one completed session,
//     counting every category, with non-punitive copy.
//  4. Focus distribution: period focus and daily/7-day average with deltas, a
//     stacked Swift Charts trend in category colours, and one row per
//     category with its share and duration (no per-category tomatoes).
//
//  The page paints the flat `canvas` itself only when used outside the pager
//  (`pagerDrawsBackdrop` is false, e.g. previews); inside `PagerCanvas` the
//  pager's shared backdrop shows through (V-08).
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
                VStack(alignment: .leading, spacing: 20) {
                    totalsCard(snapshot)
                    tomatoDetailsSection(snapshot)
                    streakSection(snapshot)
                    distributionSection(snapshot)
                }
                .padding(.horizontal, 24)
                .padding(.top, 2)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .glassHeader {
                header(snapshot, now: now)
            }
        }
        .accessibilityAction(.escape, onBack)
    }

    // MARK: - Header

    private func header(_ snapshot: SummarySnapshot, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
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

            VStack(alignment: .leading, spacing: 0) {
                Text("Summary")
                    .font(Typography.screenTitle)
                    .foregroundStyle(Palette.ink.color)
                    .accessibilityAddTraits(.isHeader)

                HStack(spacing: 4) {
                    Text(SummaryFormatting.subtitle(
                        period: period,
                        periodStart: snapshot.periodStart,
                        now: now,
                        calendar: calendar,
                        locale: locale
                    ))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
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
            .padding(.leading, 4)
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 14)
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
                Text("All categories").tag(UUID?.none)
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
            pillLabel(title: selectedCategoryName ?? "All categories")
        }
        .accessibilityLabel(Text("Category filter"))
        .accessibilityValue(Text(selectedCategoryName ?? "All categories"))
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
        .liquidGlass(in: Capsule(), interactive: true)
        .contentShape(Capsule())
    }

    private func stepButton(
        systemImage: String,
        accessibilityLabel: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Palette.ink.color)
                .frame(width: 28, height: 28)
                .liquidGlass(in: Circle(), interactive: true)
                .frame(width: 44, height: 44)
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
        let focus = SummaryFormatting.metricParts(forSeconds: snapshot.summary.focusedSeconds)
        return CardPanel(padding: 22) {
            HStack(alignment: .top, spacing: 16) {
                MetricTile("Total tomatoes", value: "\(snapshot.summary.totalTomatoes)") {
                    TomatoGlyph(outcome: .good, diameter: 24)
                }

                divider(height: 48)

                MetricTile("Total focus", value: focus.value, unit: focus.unit)
            }
        }
    }

    // MARK: - Tomato details

    private func tomatoDetailsSection(_ snapshot: SummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Tomato details")

            CardPanel(padding: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            MetricTile("Good tomatoes", value: "\(snapshot.summary.goodTomatoes)") {
                                TomatoGlyph(outcome: .good, diameter: 24)
                            }
                            SummaryDeltaBadge(
                                change: .count(from: snapshot.previous.goodTomatoes, to: snapshot.summary.goodTomatoes),
                                isPercent: false,
                                period: period
                            )
                        }

                        divider(height: 62)

                        VStack(alignment: .leading, spacing: 8) {
                            MetricTile("Bad tomatoes", value: "\(snapshot.summary.badTomatoes)") {
                                TomatoGlyph(outcome: .bad, diameter: 24)
                            }
                            SummaryDeltaBadge(
                                change: .count(from: snapshot.previous.badTomatoes, to: snapshot.summary.badTomatoes),
                                isPercent: false,
                                period: period
                            )
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 22)

                    SummaryTomatoPile(height: 104)
                }
            }
        }
    }

    // MARK: - Gentle streak

    private func streakSection(_ snapshot: SummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                "Gentle streak",
                subtitle: "Days with at least one completed session, in any category."
            )

            CardPanel(padding: 22) {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Palette.tomato.color)
                        .frame(width: 46, height: 46)
                        .liquidGlass(in: Circle())
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 6) {
                        MetricTile(
                            "Gentle streak",
                            value: SummaryFormatting.streakValue(snapshot.streak),
                            unit: SummaryFormatting.streakUnit(snapshot.streak)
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
            }
        }
    }

    // MARK: - Focus distribution

    private func distributionSection(_ snapshot: SummarySnapshot) -> some View {
        let focus = SummaryFormatting.metricParts(forSeconds: snapshot.summary.focusedSeconds)
        let average = SummaryFormatting.metricParts(forSeconds: snapshot.averageSeconds)

        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Focus distribution")

            CardPanel(padding: 22) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            MetricTile(
                                SummaryFormatting.focusTileTitle(
                                    period: period,
                                    isCurrentPeriod: snapshot.isCurrentPeriod
                                ),
                                value: focus.value,
                                unit: focus.unit
                            )
                            SummaryDeltaBadge(
                                change: .percent(
                                    from: snapshot.previous.focusedSeconds,
                                    to: snapshot.summary.focusedSeconds
                                ),
                                isPercent: true,
                                period: period
                            )
                        }

                        divider(height: 62)

                        VStack(alignment: .leading, spacing: 8) {
                            MetricTile(
                                SummaryFormatting.averageTileTitle(period),
                                value: average.value,
                                unit: average.unit
                            )
                            SummaryDeltaBadge(
                                change: .percent(
                                    from: snapshot.previousAverageSeconds,
                                    to: snapshot.averageSeconds
                                ),
                                isPercent: true,
                                period: period
                            )
                        }
                    }

                    if snapshot.hasFocus {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(SummaryFormatting.chartCaption(period))
                                .font(Typography.captionEmphasis)
                                .foregroundStyle(Palette.inkSoft.color)

                            SummaryTrendChart(
                                points: snapshot.chartPoints,
                                buckets: snapshot.chartBuckets,
                                categories: snapshot.categories,
                                period: period
                            )
                        }

                        VStack(spacing: 14) {
                            ForEach(snapshot.categories) { row in
                                SummaryCategoryRow(row: row)
                            }
                        }
                    } else {
                        emptyDistributionState
                    }
                }
            }
        }
    }

    private var emptyDistributionState: some View {
        let periodWord = SummaryFormatting.periodTitle(period).lowercased()
        let text: String
        if let selectedCategoryName {
            text = "No \(selectedCategoryName) focus yet for this \(periodWord)."
        } else {
            text = "No focus yet for this \(periodWord). Finish a session or add a manual entry from the calendar."
        }

        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.inkSoft.color)
                .accessibilityHidden(true)

            Text(text)
                .font(Typography.caption)
                .foregroundStyle(Palette.inkSoft.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Helpers

    private func divider(height: CGFloat) -> some View {
        Rectangle()
            .fill(Palette.line.color)
            .frame(width: 1, height: height)
            .accessibilityHidden(true)
    }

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

private enum SummaryPreviewData {
    @MainActor
    static func container() -> ModelContainer {
        let configuration = ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)
        let container: ModelContainer
        do {
            container = try ModelContainer(
                for: FocusCategory.self, FocusSession.self,
                configurations: configuration
            )
        } catch {
            fatalError("Preview container failed: \(error)")
        }

        let context = container.mainContext
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        let tilawah = FocusCategory(name: "Tilawah", colorHex: "#EE7D2B", systemImage: "book", sortOrder: 0)
        let hafalan = FocusCategory(name: "Hafalan", colorHex: "#7C9A6E", systemImage: "brain.head.profile", sortOrder: 1)
        let murajaah = FocusCategory(name: "Murajaah", colorHex: "#6F7FB0", systemImage: "arrow.triangle.2.circlepath", sortOrder: 2)
        let tafsir = FocusCategory(name: "Tafsir", colorHex: "#C9A45C", systemImage: "lightbulb", sortOrder: 3)
        context.insert(tilawah)
        context.insert(hafalan)
        context.insert(murajaah)
        context.insert(tafsir)

        func at(_ offset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: offset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        func completed(_ category: FocusCategory, _ offset: Int, _ hour: Int, _ minutes: Int) -> FocusSession {
            let start = at(offset, hour)
            let end = start.addingTimeInterval(TimeInterval(minutes * 60))
            return FocusSession(
                categoryID: category.id,
                startDate: start,
                endDate: end,
                plannedMinutes: minutes,
                status: .completed,
                stopReason: .timeUp,
                completedDate: end,
                elapsedSeconds: minutes * 60,
                tomatoSpawned: true
            )
        }

        func stopped(_ category: FocusCategory, _ offset: Int, _ hour: Int, _ minutes: Int) -> FocusSession {
            let start = at(offset, hour)
            return FocusSession(
                categoryID: category.id,
                startDate: start,
                endDate: start.addingTimeInterval(25 * 60),
                plannedMinutes: 25,
                status: .stopped,
                stopReason: .userStopped,
                completedDate: start.addingTimeInterval(TimeInterval(minutes * 60)),
                elapsedSeconds: minutes * 60,
                tomatoSpawned: true
            )
        }

        // Today: a varied day with a few good tomatoes and one bad tomato.
        context.insert(completed(tilawah, 0, 7, 25))
        context.insert(completed(tilawah, 0, 9, 25))
        context.insert(completed(hafalan, 0, 11, 25))
        context.insert(completed(tilawah, 0, 14, 25))
        context.insert(stopped(tafsir, 0, 15, 12))
        context.insert(completed(tafsir, 0, 16, 30))
        context.insert(completed(murajaah, 0, 19, 40))

        // Earlier days: a five-day streak and a calmer previous week.
        context.insert(completed(tilawah, -1, 9, 25))
        context.insert(completed(hafalan, -1, 17, 25))
        context.insert(completed(tilawah, -2, 8, 25))
        context.insert(completed(murajaah, -2, 20, 25))
        context.insert(completed(hafalan, -3, 9, 25))
        context.insert(completed(tilawah, -4, 10, 25))
        context.insert(completed(tafsir, -5, 16, 25))
        context.insert(stopped(hafalan, -5, 18, 10))
        context.insert(completed(tilawah, -8, 9, 25))
        context.insert(completed(tilawah, -9, 9, 25))
        context.insert(completed(murajaah, -10, 20, 25))

        try? context.save()
        return container
    }
}
#endif
