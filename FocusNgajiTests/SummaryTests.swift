//
//  SummaryTests.swift
//  FocusNgajiTests
//
//  Covers the summary page rules (#19, DECISIONS.md T-04; ARCHITECTURE.md §4):
//  good/bad tomato counts in `StatsCalculator` (overall and per category),
//  the `SummaryCalculator` snapshot (rows, per-category tomatoes, shares,
//  deltas, averages, hourly/bucket chart data, session list, recent streak
//  activity, gentle streak, navigation), `SummaryFormatting` reference labels
//  and copy, the summary-only text helpers, and the tomato artwork map.
//
//  All dates go through the fixed UTC calendar from `makeRuleCalendar()` and
//  an injected `now`, so expectations hold on any host and any day.
//

import Foundation
import Testing
import UIKit
@testable import FocusNgaji

// MARK: - Good and bad tomato counts

struct StatsSummaryTomatoTests {
    private let calendar = makeRuleCalendar()
    private let tilawah = UUID()
    private let hafalan = UUID()
    private let tafsir = UUID()

    private func date(_ hour: Int, minute: Int = 0, day: Int = 29) -> Date {
        calendar.date(
            from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)
        )!
    }

    @Test func summaryCountsGoodAndBadTomatoesOverallAndPerCategory() {
        let completed = makeRuleSession(
            categoryID: tilawah,
            startDate: date(9),
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(9),
            elapsedSeconds: 25 * 60
        )
        let badTomato = makeRuleSession(
            categoryID: tilawah,
            startDate: date(11),
            status: .stopped,
            stopReason: .userStopped,
            completedDate: date(11),
            elapsedSeconds: 10 * 60
        )
        let hafalanDone = makeRuleSession(
            categoryID: hafalan,
            startDate: date(13),
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(13),
            elapsedSeconds: 25 * 60
        )
        let tooShort = makeRuleSession(
            categoryID: tafsir,
            startDate: date(15),
            status: .stopped,
            stopReason: .userStopped,
            completedDate: date(15),
            elapsedSeconds: 4 * 60
        )
        let running = makeRuleSession(
            categoryID: tilawah,
            startDate: date(17),
            status: .running,
            elapsedSeconds: 120
        )

        let summary = StatsCalculator.summary(
            in: [completed, badTomato, hafalanDone, tooShort, running],
            period: .day,
            containing: date(20),
            calendar: calendar
        )

        #expect(summary.goodTomatoes == 2)
        #expect(summary.badTomatoes == 1)
        #expect(summary.totalTomatoes == 3)
        // Per-category counts feed the Focus Distribution rows; the tomato
        // artwork itself still has only the good and bad kinds (T-01, T-02).
        #expect(summary.goodByCategory == [tilawah: 1, hafalan: 1])
        #expect(summary.badByCategory == [tilawah: 1])
        #expect(summary.sessionsByCategory == [tilawah: 2, hafalan: 1, tafsir: 1])
        // Elapsed time still counts for a session that earned nothing (T-03).
        #expect(summary.secondsByCategory[tafsir] == 4 * 60)
        #expect(summary.secondsByCategory[tilawah] == 35 * 60)
    }

    @Test func completedIsGoodAndStoppedIsBadForEveryCategory() {
        let tafsirDone = makeRuleSession(
            categoryID: tafsir,
            startDate: date(8),
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(8),
            elapsedSeconds: 1 * 60
        )
        let hafalanStopped = makeRuleSession(
            categoryID: hafalan,
            startDate: date(10),
            status: .stopped,
            stopReason: .userStopped,
            completedDate: date(10),
            elapsedSeconds: 7 * 60
        )
        let tilawahInterrupted = makeRuleSession(
            categoryID: tilawah,
            startDate: date(12),
            status: .interrupted,
            stopReason: .interrupted,
            completedDate: date(12),
            elapsedSeconds: 5 * 60
        )

        let summary = StatsCalculator.summary(
            in: [tafsirDone, hafalanStopped, tilawahInterrupted],
            period: .day,
            containing: date(20),
            calendar: calendar
        )

        // One kind per outcome: completed → good, stopped/interrupted → bad,
        // whatever the category (T-01, T-02).
        #expect(summary.goodTomatoes == 1)
        #expect(summary.badTomatoes == 2)
        #expect(summary.totalTomatoes == 3)
        #expect(summary.goodByCategory == [tafsir: 1])
        #expect(summary.badByCategory == [hafalan: 1, tilawah: 1])
        #expect(summary.sessionsByCategory == [tafsir: 1, hafalan: 1, tilawah: 1])
    }
}

// MARK: - SummaryCalculator

struct SummaryCalculatorTests {
    private let calendar = makeRuleCalendar()
    private let tilawah = UUID()
    private let hafalan = UUID()
    private let murajaah = UUID()
    private let tafsir = UUID()

    private func date(
        _ day: Int,
        _ hour: Int = 9,
        _ minute: Int = 0,
        month: Int = 12,
        year: Int = 2026
    ) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    private var categories: [FocusCategory] {
        [
            makeCategory(id: tilawah, name: "Tilawah", colorHex: "#EE7D2B", sortOrder: 0),
            makeCategory(id: hafalan, name: "Hafalan", colorHex: "#7C9A6E", sortOrder: 1),
            makeCategory(id: murajaah, name: "Murajaah", colorHex: "#6F7FB0", sortOrder: 2),
            makeCategory(id: tafsir, name: "Tafsir", colorHex: "#C9A45C", sortOrder: 3),
        ]
    }

    private func makeCategory(
        id: UUID,
        name: String,
        colorHex: String = "#EE7D2B",
        sortOrder: Int
    ) -> FocusCategory {
        FocusCategory(
            id: id,
            name: name,
            colorHex: colorHex,
            systemImage: "book",
            focusMinutes: 25,
            sortOrder: sortOrder
        )
    }

    private func completed(_ categoryID: UUID, at start: Date, minutes: Int) -> FocusSession {
        let end = start.addingTimeInterval(TimeInterval(minutes * 60))
        return makeRuleSession(
            categoryID: categoryID,
            startDate: start,
            endDate: end,
            plannedMinutes: minutes,
            status: .completed,
            stopReason: .timeUp,
            completedDate: end,
            elapsedSeconds: minutes * 60
        )
    }

    private func stopped(_ categoryID: UUID, at start: Date, minutes: Int) -> FocusSession {
        let end = start.addingTimeInterval(TimeInterval(minutes * 60))
        return makeRuleSession(
            categoryID: categoryID,
            startDate: start,
            endDate: start.addingTimeInterval(25 * 60),
            plannedMinutes: 25,
            status: .stopped,
            stopReason: .userStopped,
            completedDate: end,
            elapsedSeconds: minutes * 60
        )
    }

    // MARK: Snapshot totals, rows, previous period

    @Test func snapshotBuildsTotalsRowsAndPreviousComparison() throws {
        let sessions = [
            // Dec 29: 125 focused minutes, 4 good tomatoes, 1 bad.
            completed(tilawah, at: date(29, 9), minutes: 25),
            completed(tilawah, at: date(29, 14), minutes: 25),
            completed(hafalan, at: date(29, 11), minutes: 25),
            stopped(tafsir, at: date(29, 15), minutes: 10),
            completed(murajaah, at: date(29, 19), minutes: 40),
            // Dec 28: 60 focused minutes, 2 good tomatoes, 1 bad.
            completed(tilawah, at: date(28, 9), minutes: 25),
            completed(hafalan, at: date(28, 11), minutes: 25),
            stopped(hafalan, at: date(28, 13), minutes: 10),
        ]

        let snapshot = SummaryCalculator.snapshot(
            sessions: sessions,
            categories: categories,
            period: .day,
            containing: date(29, 12),
            now: date(29, 20),
            calendar: calendar
        )

        #expect(snapshot.summary.focusedSeconds == 125 * 60)
        #expect(snapshot.summary.sessionCount == 5)
        #expect(snapshot.summary.goodTomatoes == 4)
        #expect(snapshot.summary.badTomatoes == 1)
        #expect(snapshot.summary.totalTomatoes == 5)
        #expect(snapshot.previous.focusedSeconds == 60 * 60)
        #expect(snapshot.previous.goodTomatoes == 2)
        #expect(snapshot.previous.badTomatoes == 1)

        // Rows are sorted by focused time, largest first.
        #expect(snapshot.categories.map(\.name) == ["Tilawah", "Murajaah", "Hafalan", "Tafsir"])
        #expect(snapshot.categories.map(\.percent) == [40, 32, 20, 8])
        #expect(snapshot.categories.map(\.percent).reduce(0, +) == 100)
        #expect(abs((snapshot.categories.first?.share ?? 0) - 0.4) < 0.0001)
        #expect(snapshot.categories[0].colorHex == "#EE7D2B")
        #expect(snapshot.categories.map(\.focusedSeconds) == [50 * 60, 40 * 60, 25 * 60, 10 * 60])

        // Rows carry the period's per-category tomatoes and session counts
        // (reference row: "3h 17m · 15 1").
        #expect(snapshot.categories.map(\.goodTomatoes) == [2, 1, 1, 0])
        #expect(snapshot.categories.map(\.badTomatoes) == [0, 0, 0, 1])
        #expect(snapshot.categories.map(\.sessionCount) == [2, 1, 1, 1])

        // Deltas against Dec 28.
        #expect(SummaryChange.count(from: snapshot.previous.goodTomatoes, to: snapshot.summary.goodTomatoes) == .up(2))
        #expect(SummaryChange.count(from: snapshot.previous.badTomatoes, to: snapshot.summary.badTomatoes) == .flat)
        #expect(SummaryChange.percent(from: snapshot.previous.focusedSeconds, to: snapshot.summary.focusedSeconds) == .up(108))

        // Streak runs through today and yesterday (all categories).
        #expect(snapshot.streak == 2)
        #expect(snapshot.countsToday)
        #expect(snapshot.isCurrentPeriod)
        #expect(!snapshot.canGoForward)
        #expect(snapshot.periodStart == date(29, 0))
        #expect(snapshot.hasFocus)
    }

    @Test func allTimeSummaryAggregatesEveryFinishedSession() {
        let sessions = [
            completed(tilawah, at: date(1, 9, month: 12), minutes: 25),
            completed(tilawah, at: date(29, 9), minutes: 25),
            stopped(tafsir, at: date(29, 15), minutes: 10),
            makeRuleSession(
                categoryID: hafalan,
                startDate: date(29, 17),
                status: .running,
                elapsedSeconds: 120
            ),
        ]

        let all = StatsCalculator.allTimeSummary(in: sessions)

        #expect(all.focusedSeconds == 60 * 60)
        #expect(all.sessionCount == 3)
        #expect(all.goodTomatoes == 2)
        #expect(all.badTomatoes == 1)
        #expect(all.goodByCategory == [tilawah: 2])
        #expect(all.badByCategory == [tafsir: 1])
        #expect(all.sessionsByCategory == [tilawah: 2, tafsir: 1])
        #expect(all.secondsByCategory[hafalan] == nil)
        #expect(StatsCalculator.allTimeSummary(in: []) == StatsSummary())
    }

    @Test func emptyPeriodHasNoRowsOrPointsAndUnavailableDeltas() {
        let snapshot = SummaryCalculator.snapshot(
            sessions: [],
            categories: categories,
            period: .day,
            containing: date(29, 12),
            now: date(29, 20),
            calendar: calendar
        )

        #expect(snapshot.summary == StatsSummary())
        #expect(snapshot.previous == StatsSummary())
        #expect(snapshot.categories.isEmpty)
        #expect(snapshot.chartPoints.isEmpty)
        #expect(!snapshot.hasFocus)
        #expect(snapshot.streak == 0)
        #expect(!snapshot.countsToday)
        #expect(SummaryChange.percent(from: 0, to: 0) == .unavailable)
        #expect(SummaryChange.count(from: 0, to: 0) == .flat)
    }

    @Test func filterRestrictsTotalsRowsChartAndAverageButNotStreak() {
        let sessions = [
            // Yesterday (other category only): keeps the gentle streak alive.
            completed(hafalan, at: date(28, 9), minutes: 25),
            // Today: Tilawah 50 m, Hafalan 25 m.
            completed(tilawah, at: date(29, 9), minutes: 25),
            completed(tilawah, at: date(29, 14), minutes: 25),
            completed(hafalan, at: date(29, 11), minutes: 25),
        ]

        let snapshot = SummaryCalculator.snapshot(
            sessions: sessions,
            categories: categories,
            period: .day,
            containing: date(29, 12),
            filterCategoryID: tilawah,
            now: date(29, 20),
            calendar: calendar
        )

        #expect(snapshot.categoryFilterID == tilawah)
        #expect(snapshot.summary.focusedSeconds == 50 * 60)
        #expect(snapshot.summary.goodTomatoes == 2)
        #expect(snapshot.summary.badTomatoes == 0)
        #expect(snapshot.categories.count == 1)
        #expect(snapshot.categories.first?.name == "Tilawah")
        #expect(snapshot.categories.first?.percent == 100)
        #expect(snapshot.categories.first?.share == 1)
        #expect(snapshot.categories.first?.goodTomatoes == 2)
        #expect(snapshot.categories.first?.badTomatoes == 0)
        #expect(snapshot.categories.first?.sessionCount == 2)
        #expect(snapshot.chartPoints.allSatisfy { $0.categoryID == tilawah })
        #expect(snapshot.chartPoints.reduce(0) { $0 + $1.focusedSeconds } == 50 * 60)
        // The 7-day average only counts Tilawah: 50 m / 7 days.
        #expect(snapshot.averageSeconds == 50 * 60 / 7)
        // Streak is global: yesterday's Hafalan session plus today.
        #expect(snapshot.streak == 2)
        #expect(snapshot.countsToday)
    }

    @Test func snapshotAllowsForwardNavigationOnlyFromPastPeriods() {
        let now = date(29, 20)
        let today = SummaryCalculator.snapshot(
            sessions: [], categories: categories, period: .day,
            containing: date(29, 12), now: now, calendar: calendar
        )
        let yesterday = SummaryCalculator.snapshot(
            sessions: [], categories: categories, period: .day,
            containing: date(28, 12), now: now, calendar: calendar
        )
        let future = SummaryCalculator.snapshot(
            sessions: [], categories: categories, period: .day,
            containing: date(30, 12), now: now, calendar: calendar
        )
        // Week of Dec 28 – Jan 3 is the current week; the week before is not.
        let thisWeek = SummaryCalculator.snapshot(
            sessions: [], categories: categories, period: .week,
            containing: date(30, 12), now: now, calendar: calendar
        )
        let lastWeek = SummaryCalculator.snapshot(
            sessions: [], categories: categories, period: .week,
            containing: date(21, 12), now: now, calendar: calendar
        )

        #expect(today.isCurrentPeriod && !today.canGoForward)
        #expect(!yesterday.isCurrentPeriod && yesterday.canGoForward)
        #expect(!future.isCurrentPeriod && !future.canGoForward)
        #expect(thisWeek.isCurrentPeriod && !thisWeek.canGoForward)
        #expect(!lastWeek.isCurrentPeriod && lastWeek.canGoForward)
    }

    // MARK: Shares, rows, deltas

    @Test func percentageSharesSumToOneHundredWithStableTies() {
        #expect(SummaryCalculator.percentageShares(for: [1, 1, 1]) == [34, 33, 33])
        #expect(SummaryCalculator.percentageShares(for: [50, 30, 16, 4]) == [50, 30, 16, 4])
        #expect(SummaryCalculator.percentageShares(for: [1, 1, 1, 1, 1, 1]) == [17, 17, 17, 17, 16, 16])
        #expect(SummaryCalculator.percentageShares(for: [1, 2, 3]) == [17, 33, 50])
        #expect(SummaryCalculator.percentageShares(for: [5, 0, 5]) == [50, 0, 50])
        #expect(SummaryCalculator.percentageShares(for: [0, 0, 0]) == [0, 0, 0])
        #expect(SummaryCalculator.percentageShares(for: []).isEmpty)
    }

    @Test func rowTieBreakUsesSortOrderThenNameAndSkipsCategoriesWithoutFocus() {
        let extra = UUID()
        let unknown = UUID()
        let list = [
            makeCategory(id: tilawah, name: "Tilawah", colorHex: "#EE7D2B", sortOrder: 2),
            makeCategory(id: hafalan, name: "Hafalan", colorHex: "#7C9A6E", sortOrder: 1),
            makeCategory(id: extra, name: "Adab", colorHex: "#6F7FB0", sortOrder: 1),
        ]
        var summary = StatsSummary()
        summary.focusedSeconds = 1_800
        summary.secondsByCategory = [tilawah: 600, hafalan: 600, extra: 600]
        // A category with no focused seconds (an unknown one here) does not get
        // a row of its own, however many tomatoes were earned that day.
        summary.goodTomatoes = 6
        summary.badTomatoes = 4
        #expect(!summary.secondsByCategory.keys.contains(unknown))

        let rows = SummaryCalculator.distributions(summary: summary, categories: list)

        // Same seconds: sortOrder 1 rows first (alphabetical: Adab before
        // Hafalan), then sortOrder 2 (Tilawah).
        #expect(rows.map(\.name) == ["Adab", "Hafalan", "Tilawah"])
        #expect(rows.map(\.percent) == [34, 33, 33])
        #expect(rows.allSatisfy { $0.focusedSeconds == 600 })
        #expect(rows.allSatisfy { $0.goodTomatoes == 0 && $0.badTomatoes == 0 && $0.sessionCount == 0 })
    }

    @Test func distributionsCarryPerCategoryTomatoesAndSessionCounts() {
        var summary = StatsSummary()
        summary.focusedSeconds = 1_000
        summary.secondsByCategory = [tilawah: 600, hafalan: 400]
        summary.goodByCategory = [tilawah: 3, hafalan: 1]
        summary.badByCategory = [tilawah: 1]
        summary.sessionsByCategory = [tilawah: 4, hafalan: 1]

        let rows = SummaryCalculator.distributions(summary: summary, categories: categories)

        #expect(rows.map(\.name) == ["Tilawah", "Hafalan"])
        #expect(rows.map(\.percent) == [60, 40])
        #expect(rows.map(\.goodTomatoes) == [3, 1])
        #expect(rows.map(\.badTomatoes) == [1, 0])
        #expect(rows.map(\.sessionCount) == [4, 1])
    }

    @Test func unknownCategoryRowUsesFallbackNameAndColour() {
        let unknown = UUID()
        var summary = StatsSummary()
        summary.focusedSeconds = 600
        summary.secondsByCategory = [unknown: 600]
        summary.goodTomatoes = 1
        summary.goodByCategory = [unknown: 1]
        summary.sessionsByCategory = [unknown: 1]

        let rows = SummaryCalculator.distributions(summary: summary, categories: categories)

        #expect(rows.count == 1)
        #expect(rows[0].name == SummaryCalculator.uncategorisedName)
        #expect(rows[0].colorHex == SummaryCalculator.fallbackColorHex)
        #expect(rows[0].percent == 100)
        #expect(rows[0].goodTomatoes == 1)
        #expect(rows[0].badTomatoes == 0)
        #expect(rows[0].sessionCount == 1)
    }

    @Test func changesClassifyCountsAndPercentages() {
        #expect(SummaryChange.count(from: 2, to: 5) == .up(3))
        #expect(SummaryChange.count(from: 5, to: 2) == .down(3))
        #expect(SummaryChange.count(from: 3, to: 3) == .flat)
        #expect(SummaryChange.count(from: 0, to: 2) == .up(2))

        #expect(SummaryChange.percent(from: 100, to: 120) == .up(20))
        #expect(SummaryChange.percent(from: 120, to: 100) == .down(17))
        #expect(SummaryChange.percent(from: 100, to: 100) == .flat)
        #expect(SummaryChange.percent(from: 1_000, to: 1_004) == .flat)
        #expect(SummaryChange.percent(from: 0, to: 50) == .new)
        #expect(SummaryChange.percent(from: 0, to: 0) == .unavailable)
    }

    // MARK: Averages

    @Test func dayAverageUsesSevenDaysEndingOnTheAnchorDay() {
        let sessions = [
            // In the current window (Dec 23 – Dec 29): 140 m over 2 days.
            completed(tilawah, at: date(29, 9), minutes: 70),
            completed(hafalan, at: date(23, 0), minutes: 70),
            // Excluded: running, the day after the window, a session before it.
            makeRuleSession(
                categoryID: tilawah,
                startDate: date(25, 9),
                status: .running,
                elapsedSeconds: 20 * 60
            ),
            completed(tafsir, at: date(30, 0), minutes: 70),
            // Previous window (Dec 16 – Dec 22): 70 m.
            completed(tilawah, at: date(22, 9), minutes: 70),
        ]

        let snapshot = SummaryCalculator.snapshot(
            sessions: sessions,
            categories: categories,
            period: .day,
            containing: date(29, 12),
            now: date(29, 20),
            calendar: calendar
        )

        #expect(snapshot.averageSeconds == 140 * 60 / 7)
        #expect(snapshot.previousAverageSeconds == 70 * 60 / 7)
        #expect(SummaryChange.percent(from: snapshot.previousAverageSeconds, to: snapshot.averageSeconds) == .up(100))
    }

    @Test func weekMonthAndYearAveragesDivideByDaysInPeriod() {
        // Week of Dec 28 – Jan 3: 140 m / 7 = 20 m/day, previous week empty.
        let week = SummaryCalculator.snapshot(
            sessions: [completed(tilawah, at: date(29, 9), minutes: 140)],
            categories: categories,
            period: .week,
            containing: date(30, 12),
            now: date(30, 20),
            calendar: calendar
        )
        #expect(week.averageSeconds == 140 * 60 / 7)
        #expect(week.previousAverageSeconds == 0)

        // December has 31 days, November has 30.
        let monthSessions = [
            completed(tilawah, at: date(1, 9, month: 12), minutes: 310),
            completed(tilawah, at: date(1, 9, month: 11), minutes: 300),
        ]
        let month = SummaryCalculator.snapshot(
            sessions: monthSessions,
            categories: categories,
            period: .month,
            containing: date(15, 12),
            now: date(29, 20),
            calendar: calendar
        )
        #expect(month.averageSeconds == 310 * 60 / 31)
        #expect(month.previousAverageSeconds == 300 * 60 / 30)

        // 2026 has 365 days; the previous year was 2025 (also 365).
        let yearSessions = [
            completed(tilawah, at: date(1, 9, month: 6, year: 2026), minutes: 365),
            completed(tilawah, at: date(1, 9, month: 6, year: 2025), minutes: 730),
        ]
        let year = SummaryCalculator.snapshot(
            sessions: yearSessions,
            categories: categories,
            period: .year,
            containing: date(29, 12),
            now: date(29, 20),
            calendar: calendar
        )
        #expect(year.averageSeconds == 365 * 60 / 365)
        #expect(year.previousAverageSeconds == 730 * 60 / 365)
    }

    // MARK: Chart buckets and points

    @Test func chartBucketsPartitionEachPeriod() {
        // Day: one hourly bucket per hour (reference Focus Hours chart).
        let day = SummaryCalculator.chartBuckets(period: .day, containing: date(29, 12), calendar: calendar)
        #expect(SummaryCalculator.dayChartBucketCount == 24)
        #expect(day.count == 24)
        #expect(day.first?.start == date(29, 0))
        #expect(day.last?.start == date(29, 23))
        #expect(day.last?.end == date(30, 0))
        #expect(day.map(\.index) == Array(0..<24))
        #expect(day[5].start == date(29, 5))
        #expect(day[5].end == date(29, 6))
        for (lhs, rhs) in zip(day, day.dropFirst()) {
            #expect(lhs.end == rhs.start)
            #expect(lhs.start < lhs.end)
        }

        // Dec 30, 2026 is a Wednesday; Monday-start week begins Dec 28.
        let week = SummaryCalculator.chartBuckets(period: .week, containing: date(30, 12), calendar: calendar)
        #expect(week.count == 7)
        #expect(week.first?.start == date(28, 0))
        #expect(week.last?.start == date(3, 0, month: 1, year: 2027))
        #expect(week.last?.end == date(4, 0, month: 1, year: 2027))
        #expect(week.map(\.index) == Array(0..<7))

        let month = SummaryCalculator.chartBuckets(period: .month, containing: date(15, 12), calendar: calendar)
        #expect(month.count == 31)
        #expect(month.first?.start == date(1, 0))
        #expect(month.last?.start == date(31, 0))
        #expect(month.last?.end == date(1, 0, month: 1, year: 2027))

        let year = SummaryCalculator.chartBuckets(period: .year, containing: date(29, 12), calendar: calendar)
        #expect(year.count == 12)
        #expect(year.first?.start == date(1, 0, month: 1))
        #expect(year.last?.start == date(1, 0, month: 12))
        #expect(year.last?.end == date(1, 0, month: 1, year: 2027))
        #expect(year.map(\.index) == Array(0..<12))
    }

    @Test func dayChartBucketsCoverTwentyThreeAndTwentyFiveHourDSTDays() throws {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        newYork.locale = Locale(identifier: "en_US_POSIX")
        let locale = Locale(identifier: "en_US_POSIX")

        // 2026: clocks spring forward on Mar 8 (23-hour day) and fall back on
        // Nov 1 (25-hour day).
        let cases: [(month: Int, day: Int, hours: Int)] = [
            (3, 8, 23),
            (11, 1, 25),
        ]
        for testCase in cases {
            let noon = try #require(newYork.date(from: DateComponents(
                year: 2026, month: testCase.month, day: testCase.day, hour: 12
            )))
            let buckets = SummaryCalculator.chartBuckets(period: .day, containing: noon, calendar: newYork)
            let dayStart = newYork.startOfDay(for: noon)
            let dayEnd = try #require(newYork.date(byAdding: .day, value: 1, to: dayStart))

            // The calendar's own hour steps are the expected boundaries.
            var expectedStarts: [Date] = []
            var cursor = dayStart
            while cursor < dayEnd {
                expectedStarts.append(cursor)
                cursor = newYork.date(byAdding: .hour, value: 1, to: cursor)
                    ?? cursor.addingTimeInterval(3_600)
            }

            #expect(buckets.count == testCase.hours, "month \(testCase.month)")
            #expect(buckets.count == expectedStarts.count, "month \(testCase.month)")
            #expect(buckets.map(\.start) == expectedStarts, "month \(testCase.month)")
            #expect(buckets.first?.start == dayStart, "month \(testCase.month)")
            #expect(buckets.last?.end == dayEnd, "month \(testCase.month)")
            #expect(buckets.allSatisfy { $0.start < $0.end }, "month \(testCase.month)")
            for (lhs, rhs) in zip(buckets, buckets.dropFirst()) {
                #expect(lhs.end == rhs.start, "month \(testCase.month)")
            }
            let covered = buckets.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) }
            #expect(covered == Double(testCase.hours * 3_600), "month \(testCase.month)")
            #expect(buckets.map(\.index) == Array(0..<testCase.hours), "month \(testCase.month)")

            // The reference's 12AM / 6AM / 12PM / 6PM ticks land on real buckets
            // even when the day skips or repeats an hour.
            let axisIndices = SummaryFormatting.chartAxisIndices(for: buckets, period: .day, calendar: newYork)
            #expect(
                axisIndices.map { newYork.component(.hour, from: buckets[$0].start) } == [0, 6, 12, 18],
                "month \(testCase.month)"
            )
            #expect(
                axisIndices.map {
                    SummaryFormatting.chartAxisLabel(
                        for: buckets[$0],
                        period: .day,
                        calendar: newYork,
                        locale: locale
                    )
                } == ["12AM", "6AM", "12PM", "6PM"],
                "month \(testCase.month)"
            )
        }
    }

    @Test func chartPointsGroupByBucketAndCategoryAndSkipRunningSessions() {
        let buckets = SummaryCalculator.chartBuckets(period: .day, containing: date(29, 12), calendar: calendar)
        let sessions = [
            // 08:10–08:35 → bucket 8 (08:00–09:00).
            completed(tilawah, at: date(29, 8, 10), minutes: 25),
            // 14:10–14:35 → bucket 14 (14:00–15:00).
            completed(tilawah, at: date(29, 14, 10), minutes: 25),
            completed(hafalan, at: date(29, 14, 20), minutes: 25),
            stopped(tafsir, at: date(29, 14, 15), minutes: 10),
            // Completes exactly at 15:00 → bucket 15 (15:00–16:00).
            makeRuleSession(
                categoryID: hafalan,
                startDate: date(29, 14, 50),
                status: .completed,
                stopReason: .timeUp,
                completedDate: date(29, 15, 0),
                elapsedSeconds: 10 * 60
            ),
            makeRuleSession(
                categoryID: tilawah,
                startDate: date(29, 16, 0),
                status: .running,
                elapsedSeconds: 20 * 60
            ),
            completed(tilawah, at: date(30, 0, 30), minutes: 25),
        ]

        let points = SummaryCalculator.chartPoints(in: sessions, buckets: buckets)

        func seconds(bucket: Int, category: UUID) -> Int? {
            points.first { $0.bucketIndex == bucket && $0.categoryID == category }?.focusedSeconds
        }

        #expect(points.count == 5)
        #expect(seconds(bucket: 8, category: tilawah) == 25 * 60)
        #expect(seconds(bucket: 14, category: tilawah) == 25 * 60)
        #expect(seconds(bucket: 14, category: hafalan) == 25 * 60)
        #expect(seconds(bucket: 14, category: tafsir) == 10 * 60)
        #expect(seconds(bucket: 15, category: hafalan) == 10 * 60)
        #expect(points.allSatisfy { $0.bucketIndex < buckets.count })
        #expect(SummaryCalculator.chartPoints(in: sessions, buckets: []).isEmpty)
    }

    @Test func chartPointTotalsMatchSummaryForEveryPeriod() {
        let sessions = [
            completed(tilawah, at: date(1, 9, month: 12), minutes: 25),
            stopped(hafalan, at: date(15, 10, month: 12), minutes: 12),
            completed(murajaah, at: date(29, 19), minutes: 40),
            completed(tafsir, at: date(3, 8, month: 3), minutes: 30),
        ]
        let now = date(29, 20)

        for period in [StatsPeriod.day, .week, .month, .year] {
            let snapshot = SummaryCalculator.snapshot(
                sessions: sessions,
                categories: categories,
                period: period,
                containing: date(29, 12),
                now: now,
                calendar: calendar
            )
            let chartTotal = snapshot.chartPoints.reduce(0) { $0 + $1.focusedSeconds }
            #expect(chartTotal == snapshot.summary.focusedSeconds, "period \(period)")
            #expect(
                Set(snapshot.chartPoints.map(\.categoryID)) == Set(snapshot.categories.map(\.categoryID)),
                "period \(period)"
            )
        }
    }

    // MARK: Session list (Pomodoro Details)

    @Test func sessionListMatchesCountedSessionsNewestFirstAndRespectsFilter() {
        let first = completed(tilawah, at: date(29, 9), minutes: 25)
        let second = completed(tilawah, at: date(29, 14), minutes: 25)
        let hafalanDone = completed(hafalan, at: date(29, 11), minutes: 25)
        let abandoned = stopped(tafsir, at: date(29, 15), minutes: 10)
        let evening = completed(murajaah, at: date(29, 19), minutes: 40)
        let running = makeRuleSession(
            categoryID: tilawah,
            startDate: date(29, 20),
            status: .running,
            elapsedSeconds: 300
        )
        let previousDay = completed(tilawah, at: date(28, 9), minutes: 25)
        // Starts on Dec 28 at 23:50 but ends and completes on Dec 29 at 00:20,
        // so it belongs to Dec 29 like everywhere else statistics count it.
        let acrossMidnight = completed(tilawah, at: date(28, 23, 50), minutes: 30)

        let all = SummaryCalculator.sessions(
            in: [first, second, hafalanDone, abandoned, evening, running, previousDay, acrossMidnight],
            period: .day,
            containing: date(29, 12),
            calendar: calendar
        )
        // Newest first by completedDate ?? startDate: 19:40, 15:10, 14:25,
        // 11:25, 09:25, 00:20.
        #expect(all.map(\.sessionID) == [evening, abandoned, second, hafalanDone, first, acrossMidnight].map(\.sessionID))

        let filtered = SummaryCalculator.sessions(
            in: [first, second, hafalanDone, abandoned, evening, running, previousDay, acrossMidnight],
            period: .day,
            containing: date(29, 12),
            filterCategoryID: tilawah,
            calendar: calendar
        )
        #expect(filtered.map(\.sessionID) == [second, first, acrossMidnight].map(\.sessionID))

        let empty = SummaryCalculator.sessions(
            in: [first],
            period: .week,
            containing: date(6, 12, month: 12),
            calendar: calendar
        )
        #expect(empty.isEmpty)
    }

    // MARK: Recent activity (Gentle Streak detail)

    @Test func recentActivityMarksCompletedDaysOldestFirstEndingToday() {
        let now = date(29, 20)
        let sessions = [
            completed(tilawah, at: date(29, 9), minutes: 25),      // today ✓
            completed(hafalan, at: date(28, 9), minutes: 25),      // yesterday ✓
            stopped(tafsir, at: date(27, 9), minutes: 10),         // bad only ✗
            completed(murajaah, at: date(26, 9), minutes: 25),     // ✓
            completed(tilawah, at: date(15, 9), minutes: 25),      // before the 14-day window
        ]

        let days = SummaryCalculator.recentActivity(
            sessions: sessions,
            endingOn: now,
            days: 14,
            calendar: calendar
        )

        #expect(days.count == 14)
        #expect(days.first?.date == date(16, 0))
        #expect(days.last?.date == date(29, 0))
        for (lhs, rhs) in zip(days, days.dropFirst()) {
            #expect(rhs.date > lhs.date)
        }
        #expect(days.map(\.id) == days.map(\.date))
        let flags = Dictionary(
            uniqueKeysWithValues: days.map { (calendar.component(.day, from: $0.date), $0.hasCompletedSession) }
        )
        #expect(flags[29] == true)
        #expect(flags[28] == true)
        #expect(flags[27] == false)
        #expect(flags[26] == true)
        #expect(flags[16] == false)
        #expect(days.filter(\.hasCompletedSession).count == 3)

        #expect(SummaryCalculator.recentActivity(
            sessions: sessions,
            endingOn: now,
            days: 0,
            calendar: calendar
        ).isEmpty)
    }

    // MARK: Gentle streak

    @Test func gentleStreakCountsEveryCategoryAndCountsFromYesterdayWhenTodayIsOpen() {
        let days = [
            completed(hafalan, at: date(26, 9), minutes: 25),
            completed(hafalan, at: date(27, 9), minutes: 25),
            completed(hafalan, at: date(28, 9), minutes: 25),
        ]
        let now = date(29, 12)

        let openToday = SummaryCalculator.snapshot(
            sessions: days,
            categories: categories,
            period: .day,
            containing: now,
            filterCategoryID: tilawah,
            now: now,
            calendar: calendar
        )
        #expect(openToday.streak == 3)
        #expect(!openToday.countsToday)

        let withToday = SummaryCalculator.snapshot(
            sessions: days + [completed(tilawah, at: date(29, 8), minutes: 25)],
            categories: categories,
            period: .day,
            containing: now,
            filterCategoryID: tilawah,
            now: now,
            calendar: calendar
        )
        #expect(withToday.streak == 4)
        #expect(withToday.countsToday)
    }
}

// MARK: - SummaryFormatting

struct SummaryFormattingTests {
    private let calendar = makeRuleCalendar()
    private let locale = Locale(identifier: "en_US_POSIX")

    private func date(
        year: Int = 2026,
        month: Int = 12,
        day: Int,
        hour: Int = 0,
        minute: Int = 0
    ) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    @Test func referenceLabelsMatchTheOwnerReferences() {
        #expect(SummaryFormatting.totalsDetailTitle == "Totals")
        #expect(SummaryFormatting.pomodoroDetailsTitle == "Pomodoro Details")
        #expect(SummaryFormatting.focusDistributionTitle == "Focus Distribution")
        #expect(SummaryFormatting.focusHoursTitle == "Focus Hours")
        #expect(SummaryFormatting.gentleStreakTitle == "Gentle Streak")
        #expect(SummaryFormatting.totalPomodorosTitle == "Total Pomodoros")
        #expect(SummaryFormatting.totalFocusTitle == "Total Focus")
        #expect(SummaryFormatting.abandonedTitle == "Abandoned")
        #expect(SummaryFormatting.allTagsTitle == "All Tags")
        #expect(SummaryFormatting.showAllTitle == "Show All")

        // The "BETA" pill and the "FocusPomo PLUS / Try Free" paywall banner
        // from the references are intentionally left out.
        let labels = [
            SummaryFormatting.totalsDetailTitle,
            SummaryFormatting.pomodoroDetailsTitle,
            SummaryFormatting.focusDistributionTitle,
            SummaryFormatting.focusHoursTitle,
            SummaryFormatting.gentleStreakTitle,
            SummaryFormatting.totalPomodorosTitle,
            SummaryFormatting.totalFocusTitle,
            SummaryFormatting.abandonedTitle,
            SummaryFormatting.allTagsTitle,
            SummaryFormatting.showAllTitle,
        ]
        for label in labels {
            let upper = label.uppercased()
            #expect(!upper.contains("BETA"))
            #expect(!upper.contains("PLUS"))
            #expect(!upper.contains("TRY FREE"))
        }
    }

    @Test func titlesFollowPeriodAndCurrentState() {
        #expect(SummaryFormatting.periodTitle(.day) == "Day")
        #expect(SummaryFormatting.periodTitle(.week) == "Week")
        #expect(SummaryFormatting.periodTitle(.month) == "Month")
        #expect(SummaryFormatting.periodTitle(.year) == "Year")

        #expect(SummaryFormatting.focusTileTitle(period: .day, isCurrentPeriod: true) == "Today's Focus")
        #expect(SummaryFormatting.focusTileTitle(period: .week, isCurrentPeriod: true) == "This Week's Focus")
        #expect(SummaryFormatting.focusTileTitle(period: .month, isCurrentPeriod: true) == "This Month's Focus")
        #expect(SummaryFormatting.focusTileTitle(period: .year, isCurrentPeriod: true) == "This Year's Focus")
        #expect(SummaryFormatting.focusTileTitle(period: .day, isCurrentPeriod: false) == "Day Focus")
        #expect(SummaryFormatting.focusTileTitle(period: .week, isCurrentPeriod: false) == "Week Focus")
        #expect(SummaryFormatting.focusTileTitle(period: .month, isCurrentPeriod: false) == "Month Focus")
        #expect(SummaryFormatting.focusTileTitle(period: .year, isCurrentPeriod: false) == "Year Focus")

        #expect(SummaryFormatting.averageTileTitle(.day) == "7-Day Avg")
        #expect(SummaryFormatting.averageTileTitle(.week) == "Daily Avg")
        #expect(SummaryFormatting.averageTileTitle(.month) == "Daily Avg")
        #expect(SummaryFormatting.averageTileTitle(.year) == "Daily Avg")

        #expect(SummaryFormatting.pomodoroTileTitle(period: .day, isCurrentPeriod: true) == "Today's Pomos")
        #expect(SummaryFormatting.pomodoroTileTitle(period: .week, isCurrentPeriod: true) == "This Week's Pomos")
        #expect(SummaryFormatting.pomodoroTileTitle(period: .month, isCurrentPeriod: true) == "This Month's Pomos")
        #expect(SummaryFormatting.pomodoroTileTitle(period: .year, isCurrentPeriod: true) == "This Year's Pomos")
        #expect(SummaryFormatting.pomodoroTileTitle(period: .day, isCurrentPeriod: false) == "Day Pomos")
        #expect(SummaryFormatting.pomodoroTileTitle(period: .week, isCurrentPeriod: false) == "Week Pomos")
        #expect(SummaryFormatting.pomodoroTileTitle(period: .month, isCurrentPeriod: false) == "Month Pomos")
        #expect(SummaryFormatting.pomodoroTileTitle(period: .year, isCurrentPeriod: false) == "Year Pomos")
    }

    @Test func headerSubtitleFormatsEachPeriod() {
        let now = date(day: 29, hour: 20)

        #expect(
            SummaryFormatting.subtitle(period: .day, periodStart: date(day: 29), now: now, calendar: calendar, locale: locale)
                == "Dec 29, Today"
        )
        #expect(
            SummaryFormatting.subtitle(period: .day, periodStart: date(day: 28), now: now, calendar: calendar, locale: locale)
                == "Dec 28, Yesterday"
        )
        #expect(
            SummaryFormatting.subtitle(period: .day, periodStart: date(day: 27), now: now, calendar: calendar, locale: locale)
                == "Dec 27, Sun"
        )
        #expect(
            SummaryFormatting.subtitle(period: .week, periodStart: date(day: 28), now: now, calendar: calendar, locale: locale)
                == "Dec 28 – Jan 3"
        )
        #expect(
            SummaryFormatting.subtitle(period: .month, periodStart: date(day: 1), now: now, calendar: calendar, locale: locale)
                == "December 2026"
        )
        #expect(
            SummaryFormatting.subtitle(period: .year, periodStart: date(month: 1, day: 1), now: now, calendar: calendar, locale: locale)
                == "2026"
        )
    }

    @Test func detailSubtitleAppendsTheActiveCategoryFilter() {
        let now = date(day: 29, hour: 20)

        #expect(
            SummaryFormatting.detailSubtitle(
                period: .day,
                periodStart: date(day: 29),
                selectedCategoryName: nil,
                now: now,
                calendar: calendar,
                locale: locale
            ) == "Dec 29, Today"
        )
        #expect(
            SummaryFormatting.detailSubtitle(
                period: .day,
                periodStart: date(day: 29),
                selectedCategoryName: "Tilawah",
                now: now,
                calendar: calendar,
                locale: locale
            ) == "Dec 29, Today · Tilawah"
        )
    }

    @Test func metricSegmentsFormatSecondsMinutesAndHours() {
        #expect(SummaryFormatting.metricSegments(forSeconds: 0) == [
            MetricSegment(text: "0", isUnit: false),
            MetricSegment(text: "m", isUnit: true),
        ])
        #expect(SummaryFormatting.metricSegments(forSeconds: 45) == [
            MetricSegment(text: "45", isUnit: false),
            MetricSegment(text: "s", isUnit: true),
        ])
        #expect(SummaryFormatting.metricSegments(forSeconds: 60) == [
            MetricSegment(text: "1", isUnit: false),
            MetricSegment(text: "m", isUnit: true),
        ])
        #expect(SummaryFormatting.metricSegments(forSeconds: 25 * 60) == [
            MetricSegment(text: "25", isUnit: false),
            MetricSegment(text: "m", isUnit: true),
        ])
        #expect(SummaryFormatting.metricSegments(forSeconds: 90 * 60) == [
            MetricSegment(text: "1", isUnit: false),
            MetricSegment(text: "h", isUnit: true),
            MetricSegment(text: "30", isUnit: false),
            MetricSegment(text: "m", isUnit: true),
        ])
        #expect(SummaryFormatting.metricSegments(forSeconds: 3 * 3_600) == [
            MetricSegment(text: "3", isUnit: false),
            MetricSegment(text: "h", isUnit: true),
        ])
        #expect(SummaryFormatting.metricSegments(forSeconds: 3 * 3_600 + 5 * 60) == [
            MetricSegment(text: "3", isUnit: false),
            MetricSegment(text: "h", isUnit: true),
            MetricSegment(text: "5", isUnit: false),
            MetricSegment(text: "m", isUnit: true),
        ])
        #expect(SummaryFormatting.metricSegments(forSeconds: -120) == [
            MetricSegment(text: "0", isUnit: false),
            MetricSegment(text: "m", isUnit: true),
        ])

        #expect(SummaryFormatting.durationText(forSeconds: 0) == "0 m")
        #expect(SummaryFormatting.durationText(forSeconds: 25 * 60) == "25 m")
        #expect(SummaryFormatting.durationText(forSeconds: 90 * 60) == "1 h 30 m")
        #expect(SummaryFormatting.durationText(forSeconds: 3 * 3_600) == "3 h")
    }

    @Test func compactDurationFormatsWithoutSpaces() {
        #expect(SummaryFormatting.compactDuration(forSeconds: 0) == "0s")
        #expect(SummaryFormatting.compactDuration(forSeconds: 45) == "45s")
        #expect(SummaryFormatting.compactDuration(forSeconds: 59) == "59s")
        #expect(SummaryFormatting.compactDuration(forSeconds: 60) == "1m")
        #expect(SummaryFormatting.compactDuration(forSeconds: 25 * 60) == "25m")
        #expect(SummaryFormatting.compactDuration(forSeconds: 60 * 60) == "1h")
        #expect(SummaryFormatting.compactDuration(forSeconds: 3 * 3_600 + 17 * 60) == "3h 17m")
        #expect(SummaryFormatting.compactDuration(forSeconds: 3 * 3_600 + 5 * 60 + 30) == "3h 5m")
        #expect(SummaryFormatting.compactDuration(forSeconds: -5) == "0s")
    }

    @Test func axisLabelsFormatDurations() {
        #expect(SummaryFormatting.axisDurationLabel(minutes: 0) == "0m")
        #expect(SummaryFormatting.axisDurationLabel(minutes: 45) == "45m")
        #expect(SummaryFormatting.axisDurationLabel(minutes: 60) == "1h")
        #expect(SummaryFormatting.axisDurationLabel(minutes: 90) == "1h 30m")
        #expect(SummaryFormatting.axisDurationLabel(minutes: -5) == "0m")
    }

    @Test func axisScaleChoosesNiceTicksWithAtMostFourLabels() {
        // A four-hour peak reads 1h / 2h / 3h / 4h like the reference chart.
        let fourHours = SummaryFormatting.axisScale(maxMinutes: 240)
        #expect(fourHours.topMinutes == 240)
        #expect(fourHours.ticks == [60, 120, 180, 240])
        #expect(fourHours.ticks.map { SummaryFormatting.axisDurationLabel(minutes: $0) } == ["1h", "2h", "3h", "4h"])

        let threeHours = SummaryFormatting.axisScale(maxMinutes: 150)
        #expect(threeHours.topMinutes == 180)
        #expect(threeHours.ticks == [60, 120, 180])

        let minutes = SummaryFormatting.axisScale(maxMinutes: 25)
        #expect(minutes.topMinutes == 30)
        #expect(minutes.ticks == [10, 20, 30])

        let tiny = SummaryFormatting.axisScale(maxMinutes: 0)
        #expect(tiny.topMinutes == 5)
        #expect(tiny.ticks == [5])

        // Property: ticks stay ascending, positive, at most four, and reach top.
        for peak in stride(from: 1.0, through: 2_000.0, by: 37.0) {
            let scale = SummaryFormatting.axisScale(maxMinutes: peak)
            #expect(scale.ticks.count >= 1 && scale.ticks.count <= 4, "peak \(peak)")
            #expect(scale.ticks.last == scale.topMinutes, "peak \(peak)")
            #expect(scale.topMinutes >= peak, "peak \(peak)")
            #expect(scale.ticks.allSatisfy { $0 > 0 }, "peak \(peak)")
            for (lhs, rhs) in zip(scale.ticks, scale.ticks.dropFirst()) {
                #expect(lhs < rhs, "peak \(peak)")
            }
        }
    }

    @Test func hourTickLabelFormatsTwelveHourClock() {
        #expect(SummaryFormatting.hourTickLabel(hour: 0) == "12AM")
        #expect(SummaryFormatting.hourTickLabel(hour: 1) == "1AM")
        #expect(SummaryFormatting.hourTickLabel(hour: 6) == "6AM")
        #expect(SummaryFormatting.hourTickLabel(hour: 11) == "11AM")
        #expect(SummaryFormatting.hourTickLabel(hour: 12) == "12PM")
        #expect(SummaryFormatting.hourTickLabel(hour: 13) == "1PM")
        #expect(SummaryFormatting.hourTickLabel(hour: 18) == "6PM")
        #expect(SummaryFormatting.hourTickLabel(hour: 23) == "11PM")
        #expect(SummaryFormatting.hourTickLabel(hour: 24) == "12AM")
        #expect(SummaryFormatting.hourTickLabel(hour: -1) == "11PM")
    }

    @Test func chartAxisLabelsAndIndicesMatchPeriod() {
        let day = SummaryCalculator.chartBuckets(period: .day, containing: date(day: 29, hour: 12), calendar: calendar)
        #expect(day.count == 24)
        #expect(SummaryFormatting.chartAxisLabel(for: day[0], period: .day, calendar: calendar, locale: locale) == "12AM")
        #expect(SummaryFormatting.chartAxisLabel(for: day[6], period: .day, calendar: calendar, locale: locale) == "6AM")
        #expect(SummaryFormatting.chartAxisLabel(for: day[12], period: .day, calendar: calendar, locale: locale) == "12PM")
        #expect(SummaryFormatting.chartAxisLabel(for: day[18], period: .day, calendar: calendar, locale: locale) == "6PM")
        #expect(SummaryFormatting.chartAxisIndices(for: day, period: .day, calendar: calendar) == [0, 6, 12, 18])

        let week = SummaryCalculator.chartBuckets(period: .week, containing: date(day: 30, hour: 12), calendar: calendar)
        #expect(SummaryFormatting.chartAxisLabel(for: week[0], period: .week, calendar: calendar, locale: locale) == "M")
        #expect(SummaryFormatting.chartAxisLabel(for: week[1], period: .week, calendar: calendar, locale: locale) == "T")
        #expect(SummaryFormatting.chartAxisIndices(for: week, period: .week, calendar: calendar) == Array(0..<7))

        let month = SummaryCalculator.chartBuckets(period: .month, containing: date(day: 15), calendar: calendar)
        #expect(SummaryFormatting.chartAxisLabel(for: month[0], period: .month, calendar: calendar, locale: locale) == "1")
        #expect(SummaryFormatting.chartAxisLabel(for: month[30], period: .month, calendar: calendar, locale: locale) == "31")
        #expect(SummaryFormatting.chartAxisIndices(for: month, period: .month, calendar: calendar) == [0, 5, 10, 15, 20, 25, 30])

        let year = SummaryCalculator.chartBuckets(period: .year, containing: date(day: 29), calendar: calendar)
        #expect(SummaryFormatting.chartAxisLabel(for: year[0], period: .year, calendar: calendar, locale: locale) == "J")
        #expect(SummaryFormatting.chartAxisLabel(for: year[11], period: .year, calendar: calendar, locale: locale) == "D")
        #expect(SummaryFormatting.chartAxisIndices(for: year, period: .year, calendar: calendar) == Array(0..<12))

        for period in [StatsPeriod.day, .week, .month, .year] {
            #expect(SummaryFormatting.chartAxisIndices(for: [], period: period, calendar: calendar).isEmpty)
        }
    }

    @Test func bucketTitleFormatsEachPeriod() {
        let day = SummaryCalculator.chartBuckets(period: .day, containing: date(day: 29, hour: 12), calendar: calendar)
        #expect(
            SummaryFormatting.bucketTitle(for: day[0], period: .day, calendar: calendar, locale: locale)
                == "12:00 AM – 1:00 AM"
        )
        #expect(
            SummaryFormatting.bucketTitle(for: day[14], period: .day, calendar: calendar, locale: locale)
                == "2:00 PM – 3:00 PM"
        )

        let week = SummaryCalculator.chartBuckets(period: .week, containing: date(day: 30, hour: 12), calendar: calendar)
        #expect(
            SummaryFormatting.bucketTitle(for: week[0], period: .week, calendar: calendar, locale: locale)
                == "Mon, Dec 28"
        )

        let month = SummaryCalculator.chartBuckets(period: .month, containing: date(day: 15), calendar: calendar)
        #expect(
            SummaryFormatting.bucketTitle(for: month[4], period: .month, calendar: calendar, locale: locale)
                == "Dec 5"
        )

        let year = SummaryCalculator.chartBuckets(period: .year, containing: date(day: 29), calendar: calendar)
        #expect(
            SummaryFormatting.bucketTitle(for: year[11], period: .year, calendar: calendar, locale: locale)
                == "December 2026"
        )
    }

    @Test func deltaTextAndAccessibilityLabels() {
        #expect(SummaryFormatting.deltaText(.up(7)) == "▲ 7")
        #expect(SummaryFormatting.deltaText(.down(20), isPercent: true) == "▼ 20%")
        #expect(SummaryFormatting.deltaText(.flat) == "No change")
        #expect(SummaryFormatting.deltaText(.new) == "New")
        #expect(SummaryFormatting.deltaText(.unavailable) == nil)

        #expect(SummaryFormatting.deltaNumberText(7, isPercent: false) == "7")
        #expect(SummaryFormatting.deltaNumberText(20, isPercent: true) == "20%")

        #expect(SummaryFormatting.deltaAccessibilityLabel(.up(7), isPercent: false, period: .day) == "Up 7 from the previous day")
        #expect(SummaryFormatting.deltaAccessibilityLabel(.down(20), isPercent: true, period: .week) == "Down 20 percent from the previous week")
        #expect(SummaryFormatting.deltaAccessibilityLabel(.flat, isPercent: false, period: .month) == "No change from the previous month")
        #expect(SummaryFormatting.deltaAccessibilityLabel(.new, isPercent: true, period: .year) == "New this year")
        #expect(SummaryFormatting.deltaAccessibilityLabel(.unavailable, isPercent: true, period: .day) == nil)
    }

    @Test func streakCopyIsGentleAndNeverPunitive() {
        #expect(SummaryFormatting.streakValue(5) == "5")
        #expect(SummaryFormatting.streakUnit(0) == "days")
        #expect(SummaryFormatting.streakUnit(1) == "day")
        #expect(SummaryFormatting.streakUnit(5) == "days")

        #expect(
            SummaryFormatting.streakMessage(streak: 0, countsToday: false)
                == "Finish a session whenever you're ready — no rush."
        )
        #expect(
            SummaryFormatting.streakMessage(streak: 1, countsToday: true)
                == "You've shown up 1 day in a row, today included. Keep going at your own pace."
        )
        #expect(
            SummaryFormatting.streakMessage(streak: 3, countsToday: false)
                == "You've shown up 3 days in a row. Today is still open — no rush."
        )

        #expect(SummaryFormatting.streakCompletedLegend == "Completed session")
        #expect(SummaryFormatting.streakRestLegend == "Rest day")
        #expect(SummaryFormatting.streakDayAccessibilityLabel(dateText: "Dec 29", hasCompletedSession: true) == "Dec 29, completed session")
        #expect(SummaryFormatting.streakDayAccessibilityLabel(dateText: "Dec 28", hasCompletedSession: false) == "Dec 28, no completed session")

        let punitive = ["lost", "lose", "broken", "break", "missed", "fail", "don't", "streak lost"]
        let copy = [
            SummaryFormatting.streakExplanation,
            SummaryFormatting.streakCompletedLegend,
            SummaryFormatting.streakRestLegend,
        ] + (0...10).flatMap { streak in
            [false, true].map { countsToday in
                SummaryFormatting.streakMessage(streak: streak, countsToday: countsToday)
            }
        }
        for text in copy {
            let lower = text.lowercased()
            for word in punitive {
                #expect(!lower.contains(word), "unexpected '\(word)' in '\(text)'")
            }
        }
    }

    @Test func rowSummaryPartsMatchReferenceOrderAndOmitZeroCounts() {
        let full = SummaryFormatting.rowSummaryParts(
            focusedSeconds: 3 * 3_600 + 17 * 60,
            goodTomatoes: 15,
            badTomatoes: 1
        )
        #expect(full.duration == "3h 17m")
        #expect(full.good == 15)
        #expect(full.bad == 1)

        let clean = SummaryFormatting.rowSummaryParts(
            focusedSeconds: 50 * 60,
            goodTomatoes: 2,
            badTomatoes: 0
        )
        #expect(clean.duration == "50m")
        #expect(clean.good == 2)
        #expect(clean.bad == nil)

        let abandonedOnly = SummaryFormatting.rowSummaryParts(
            focusedSeconds: 10 * 60,
            goodTomatoes: 0,
            badTomatoes: 1
        )
        #expect(abandonedOnly.duration == "10m")
        #expect(abandonedOnly.good == nil)
        #expect(abandonedOnly.bad == 1)

        let none = SummaryFormatting.rowSummaryParts(
            focusedSeconds: 45,
            goodTomatoes: 0,
            badTomatoes: 0
        )
        #expect(none.duration == "45s")
        #expect(none.good == nil)
        #expect(none.bad == nil)
    }

    @Test func rowAccessibilityLabelIncludesShareDurationAndTomatoes() {
        #expect(
            SummaryFormatting.rowAccessibilityLabel(
                name: "Tilawah",
                percent: 50,
                focusedSeconds: 3 * 3_600 + 17 * 60
            ) == "Tilawah, 50 percent, 3 hours 17 minutes"
        )

        #expect(
            SummaryFormatting.rowAccessibilityLabel(
                name: "Tilawah",
                percent: 50,
                focusedSeconds: 3 * 3_600 + 17 * 60,
                goodTomatoes: 15,
                badTomatoes: 1
            ) == "Tilawah, 50 percent, 3 hours 17 minutes, 15 good tomatoes, 1 bad tomato"
        )

        #expect(
            SummaryFormatting.rowAccessibilityLabel(
                name: "Hafalan",
                percent: 100,
                focusedSeconds: 15 * 60,
                goodTomatoes: 1
            ) == "Hafalan, 100 percent, 15 minutes, 1 good tomato"
        )

        #expect(
            SummaryFormatting.rowAccessibilityLabel(
                name: "Tafsir",
                percent: 10,
                focusedSeconds: 10 * 60,
                badTomatoes: 1
            ) == "Tafsir, 10 percent, 10 minutes, 1 bad tomato"
        )
    }

    @Test func emptyMessagesNamePeriodAndOptionalCategory() {
        #expect(
            SummaryFormatting.emptyFocusMessage(selectedCategoryName: nil, period: .day)
                == "No focus yet for this day. Finish a session or add a manual entry from the calendar."
        )
        #expect(
            SummaryFormatting.emptyFocusMessage(selectedCategoryName: "Tilawah", period: .week)
                == "No Tilawah focus yet for this week."
        )
        #expect(
            SummaryFormatting.emptySessionsMessage(selectedCategoryName: nil, period: .day)
                == "No pomodoros yet for this day."
        )
        #expect(
            SummaryFormatting.emptySessionsMessage(selectedCategoryName: "Tilawah", period: .month)
                == "No Tilawah pomodoros yet for this month."
        )
    }

    @Test func countTextsAgreeWithTheirCounts() {
        #expect(SummaryFormatting.sessionCountText(0) == "0 sessions")
        #expect(SummaryFormatting.sessionCountText(1) == "1 session")
        #expect(SummaryFormatting.sessionCountText(7) == "7 sessions")

        #expect(SummaryFormatting.tomatoCountText(1, good: true) == "1 good tomato")
        #expect(SummaryFormatting.tomatoCountText(2, good: true) == "2 good tomatoes")
        #expect(SummaryFormatting.tomatoCountText(1, good: false) == "1 bad tomato")
        #expect(SummaryFormatting.tomatoCountText(2, good: false) == "2 bad tomatoes")
    }
}

// MARK: - Session bridge

struct SummarySessionBridgeTests {
    private let calendar = makeRuleCalendar()
    private let category = UUID()

    private func date(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(
            from: DateComponents(year: 2026, month: 12, day: 29, hour: hour, minute: minute)
        )!
    }

    @Test func weekSessionBridgeMirrorsTimelineBuilderRules() {
        let start = date(9)
        let completed = makeRuleSession(
            categoryID: category,
            startDate: start,
            endDate: start.addingTimeInterval(25 * 60),
            plannedMinutes: 25,
            status: .completed,
            stopReason: .timeUp,
            completedDate: start.addingTimeInterval(25 * 60),
            elapsedSeconds: 25 * 60
        )

        let bridged = WeekSession(session: completed)
        #expect(bridged.block.sessionID == completed.sessionID)
        #expect(bridged.block.categoryID == category)
        #expect(bridged.block.start == start)
        #expect(bridged.block.end == start.addingTimeInterval(25 * 60))
        #expect(bridged.block.focusedSeconds == 25 * 60)
        #expect(!bridged.block.isManual)
        #expect(bridged.status == .completed)
        #expect(bridged.outcome == .good)
        #expect(bridged.plannedMinutes == 25)

        // Stopped under five minutes: focused time kept, no tomato.
        let stoppedShort = makeRuleSession(
            categoryID: category,
            startDate: start,
            status: .stopped,
            stopReason: .userStopped,
            completedDate: start.addingTimeInterval(4 * 60),
            elapsedSeconds: 4 * 60
        )
        let shortSession = WeekSession(session: stoppedShort)
        #expect(shortSession.block.end == start.addingTimeInterval(4 * 60))
        #expect(shortSession.block.focusedSeconds == 4 * 60)
        #expect(shortSession.outcome == .none)

        // Stopped from five minutes up: bad tomato.
        let stoppedLong = makeRuleSession(
            categoryID: category,
            startDate: start,
            status: .interrupted,
            stopReason: .interrupted,
            completedDate: start.addingTimeInterval(6 * 60),
            elapsedSeconds: 6 * 60
        )
        #expect(WeekSession(session: stoppedLong).outcome == .bad)

        // Running session with no end date: end clamps to start + elapsed.
        let running = makeRuleSession(
            categoryID: category,
            startDate: start,
            status: .running,
            elapsedSeconds: 120
        )
        let runningSession = WeekSession(session: running)
        #expect(runningSession.block.end == start.addingTimeInterval(120))
        #expect(runningSession.outcome == .none)
    }
}

// MARK: - Tomato artwork

struct TomatoArtTests {
    @Test func tomatoArtMapsGoodAndBadToTheOwnerArtwork() {
        #expect(TomatoArt.goodAssetName == "tomato")
        #expect(TomatoArt.badAssetName == "tomato-failed-2")
        #expect(TomatoArt.assetName(for: .good) == "tomato")
        #expect(TomatoArt.assetName(for: .bad) == "tomato-failed-2")
        #expect(TomatoArt.assetName(for: .none) == nil)
    }

    @Test func tomatoArtworkLoadsFromTheAppCatalogAsASquareImage() throws {
        for outcome in [TomatoOutcome.good, .bad] {
            let name = try #require(TomatoArt.assetName(for: outcome))
            let image = try #require(UIImage(named: name), "missing asset \(name)")
            #expect(image.size.width > 0)
            #expect(image.size.width == image.size.height)
        }
    }
}
