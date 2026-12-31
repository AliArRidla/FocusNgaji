//
//  SummaryTests.swift
//  FocusNgajiTests
//
//  Covers the summary page rules (#19, DECISIONS.md T-04; ARCHITECTURE.md §4):
//  good/bad tomato counts in `StatsCalculator`, the `SummaryCalculator`
//  snapshot (rows, shares, deltas, averages, chart buckets/points, gentle
//  streak, navigation), `SummaryFormatting` copy, and the tomato artwork map.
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

    @Test func summaryCountsGoodAndBadTomatoesWithoutSplittingByCategory() {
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

        // Deltas against Dec 28. Rows carry no per-category tomato counts.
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
    }

    @Test func unknownCategoryRowUsesFallbackNameAndColour() {
        let unknown = UUID()
        var summary = StatsSummary()
        summary.focusedSeconds = 600
        summary.secondsByCategory = [unknown: 600]
        summary.goodTomatoes = 1

        let rows = SummaryCalculator.distributions(summary: summary, categories: categories)

        #expect(rows.count == 1)
        #expect(rows[0].name == SummaryCalculator.uncategorisedName)
        #expect(rows[0].colorHex == SummaryCalculator.fallbackColorHex)
        #expect(rows[0].percent == 100)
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
        let day = SummaryCalculator.chartBuckets(period: .day, containing: date(29, 12), calendar: calendar)
        #expect(day.count == 8)
        #expect(day.first?.start == date(29, 0))
        #expect(day.last?.start == date(29, 21))
        #expect(day.last?.end == date(30, 0))
        #expect(day.map(\.index) == Array(0..<8))
        for (lhs, rhs) in zip(day, day.dropFirst()) {
            #expect(lhs.end == rhs.start)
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

            #expect(buckets.count == 8, "month \(testCase.month)")
            #expect(buckets.first?.start == dayStart, "month \(testCase.month)")
            #expect(buckets.last?.end == dayEnd, "month \(testCase.month)")
            #expect(buckets.allSatisfy { $0.start < $0.end }, "month \(testCase.month)")
            for (lhs, rhs) in zip(buckets, buckets.dropFirst()) {
                #expect(lhs.end == rhs.start, "month \(testCase.month)")
            }
            let covered = buckets.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) }
            #expect(covered == Double(testCase.hours * 3_600), "month \(testCase.month)")
            #expect(
                buckets.map { newYork.component(.hour, from: $0.start) } == [0, 3, 6, 9, 12, 15, 18, 21],
                "month \(testCase.month)"
            )
        }
    }

    @Test func chartPointsGroupByBucketAndCategoryAndSkipRunningSessions() {
        let buckets = SummaryCalculator.chartBuckets(period: .day, containing: date(29, 12), calendar: calendar)
        let sessions = [
            // 08:10–08:35 → bucket 2 (06:00–09:00).
            completed(tilawah, at: date(29, 8, 10), minutes: 25),
            // 14:10–14:35 → bucket 4 (12:00–15:00).
            completed(tilawah, at: date(29, 14, 10), minutes: 25),
            completed(hafalan, at: date(29, 14, 20), minutes: 25),
            stopped(tafsir, at: date(29, 14, 15), minutes: 10),
            // Completes exactly at 15:00 → bucket 5 (15:00–18:00).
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
        #expect(seconds(bucket: 2, category: tilawah) == 25 * 60)
        #expect(seconds(bucket: 4, category: tilawah) == 25 * 60)
        #expect(seconds(bucket: 4, category: hafalan) == 25 * 60)
        #expect(seconds(bucket: 4, category: tafsir) == 10 * 60)
        #expect(seconds(bucket: 5, category: hafalan) == 10 * 60)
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

    @Test func titlesFollowPeriodAndCurrentState() {
        #expect(SummaryFormatting.periodTitle(.day) == "Day")
        #expect(SummaryFormatting.periodTitle(.week) == "Week")
        #expect(SummaryFormatting.periodTitle(.month) == "Month")
        #expect(SummaryFormatting.periodTitle(.year) == "Year")
        #expect(SummaryFormatting.focusTileTitle(period: .day, isCurrentPeriod: true) == "Today's focus")
        #expect(SummaryFormatting.focusTileTitle(period: .week, isCurrentPeriod: true) == "This week's focus")
        #expect(SummaryFormatting.focusTileTitle(period: .month, isCurrentPeriod: true) == "This month's focus")
        #expect(SummaryFormatting.focusTileTitle(period: .year, isCurrentPeriod: true) == "This year's focus")
        #expect(SummaryFormatting.focusTileTitle(period: .day, isCurrentPeriod: false) == "Day focus")
        #expect(SummaryFormatting.focusTileTitle(period: .week, isCurrentPeriod: false) == "Week focus")
        #expect(SummaryFormatting.focusTileTitle(period: .month, isCurrentPeriod: false) == "Month focus")
        #expect(SummaryFormatting.focusTileTitle(period: .year, isCurrentPeriod: false) == "Year focus")

        #expect(SummaryFormatting.averageTileTitle(.day) == "7-day avg")
        #expect(SummaryFormatting.averageTileTitle(.week) == "Daily avg")
        #expect(SummaryFormatting.averageTileTitle(.month) == "Daily avg")
        #expect(SummaryFormatting.averageTileTitle(.year) == "Daily avg")

        #expect(SummaryFormatting.chartCaption(.day) == "Focus by 3-hour block")
        #expect(SummaryFormatting.chartCaption(.week) == "Focus by day")
        #expect(SummaryFormatting.chartCaption(.month) == "Focus by day")
        #expect(SummaryFormatting.chartCaption(.year) == "Focus by month")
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

    @Test func metricPartsFormatSecondsMinutesAndHours() {
        #expect(SummaryFormatting.metricParts(forSeconds: 0).value == "0")
        #expect(SummaryFormatting.metricParts(forSeconds: 0).unit == "m")
        #expect(SummaryFormatting.metricParts(forSeconds: 45).value == "45")
        #expect(SummaryFormatting.metricParts(forSeconds: 45).unit == "s")
        #expect(SummaryFormatting.metricParts(forSeconds: 60).value == "1")
        #expect(SummaryFormatting.metricParts(forSeconds: 60).unit == "m")
        #expect(SummaryFormatting.metricParts(forSeconds: 25 * 60).value == "25")
        #expect(SummaryFormatting.metricParts(forSeconds: 25 * 60).unit == "m")
        #expect(SummaryFormatting.metricParts(forSeconds: 90 * 60).value == "1")
        #expect(SummaryFormatting.metricParts(forSeconds: 90 * 60).unit == "h 30 m")
        #expect(SummaryFormatting.metricParts(forSeconds: 3 * 3_600).value == "3")
        #expect(SummaryFormatting.metricParts(forSeconds: 3 * 3_600).unit == "h")
        #expect(SummaryFormatting.metricParts(forSeconds: -120).value == "0")
    }

    @Test func axisLabelsFormatDurations() {
        #expect(SummaryFormatting.axisDurationLabel(minutes: 0) == "0m")
        #expect(SummaryFormatting.axisDurationLabel(minutes: 45) == "45m")
        #expect(SummaryFormatting.axisDurationLabel(minutes: 60) == "1h")
        #expect(SummaryFormatting.axisDurationLabel(minutes: 90) == "1h 30m")
        #expect(SummaryFormatting.axisDurationLabel(minutes: -5) == "0m")
    }

    @Test func chartAxisLabelsAndIndicesMatchPeriod() {
        let day = SummaryCalculator.chartBuckets(period: .day, containing: date(day: 29, hour: 12), calendar: calendar)
        #expect(SummaryFormatting.chartAxisLabel(for: day[0], period: .day, calendar: calendar, locale: locale) == "00")
        #expect(SummaryFormatting.chartAxisLabel(for: day[4], period: .day, calendar: calendar, locale: locale) == "12")

        let week = SummaryCalculator.chartBuckets(period: .week, containing: date(day: 30, hour: 12), calendar: calendar)
        #expect(SummaryFormatting.chartAxisLabel(for: week[0], period: .week, calendar: calendar, locale: locale) == "M")
        #expect(SummaryFormatting.chartAxisLabel(for: week[1], period: .week, calendar: calendar, locale: locale) == "T")

        let month = SummaryCalculator.chartBuckets(period: .month, containing: date(day: 15), calendar: calendar)
        #expect(SummaryFormatting.chartAxisLabel(for: month[0], period: .month, calendar: calendar, locale: locale) == "1")
        #expect(SummaryFormatting.chartAxisLabel(for: month[30], period: .month, calendar: calendar, locale: locale) == "31")

        let year = SummaryCalculator.chartBuckets(period: .year, containing: date(day: 29), calendar: calendar)
        #expect(SummaryFormatting.chartAxisLabel(for: year[0], period: .year, calendar: calendar, locale: locale) == "J")
        #expect(SummaryFormatting.chartAxisLabel(for: year[11], period: .year, calendar: calendar, locale: locale) == "D")

        #expect(SummaryFormatting.chartAxisIndices(bucketCount: 8, period: .day) == Array(0..<8))
        #expect(SummaryFormatting.chartAxisIndices(bucketCount: 7, period: .week) == Array(0..<7))
        #expect(SummaryFormatting.chartAxisIndices(bucketCount: 12, period: .year) == Array(0..<12))
        #expect(SummaryFormatting.chartAxisIndices(bucketCount: 31, period: .month) == [0, 5, 10, 15, 20, 25, 30])
        #expect(SummaryFormatting.chartAxisIndices(bucketCount: 0, period: .month).isEmpty)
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

        let punitive = ["lost", "lose", "broken", "break", "missed", "fail", "don't"]
        for streak in 0...10 {
            for countsToday in [false, true] {
                let message = SummaryFormatting.streakMessage(streak: streak, countsToday: countsToday).lowercased()
                for word in punitive {
                    #expect(!message.contains(word), "streak \(streak): unexpected '\(word)' in '\(message)'")
                }
            }
        }
    }

    @Test func rowAccessibilityLabelIncludesShareAndDurationOnly() {
        let label = SummaryFormatting.rowAccessibilityLabel(
            name: "Tilawah",
            percent: 50,
            focusedSeconds: 3 * 3_600 + 17 * 60
        )
        #expect(label == "Tilawah, 50 percent, 3 hours 17 minutes")

        let simple = SummaryFormatting.rowAccessibilityLabel(
            name: "Hafalan",
            percent: 100,
            focusedSeconds: 15 * 60
        )
        #expect(simple == "Hafalan, 100 percent, 15 minutes")
        #expect(!label.lowercased().contains("tomato"))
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
