//
//  StatsAndTimelineTests.swift
//  FocusNgajiTests
//
//  Covers `StatsCalculator`, `TimelineBuilder`, and `StreakCalculator`
//  (ARCHITECTURE.md §4, DECISIONS.md T-03, T-04, T-05, T-06): period
//  aggregation, calendar blocks, and the gentle streak.
//
//  All dates go through the fixed UTC calendar from `makeRuleCalendar()` so
//  the expectations hold on any host.
//

import Foundation
import Testing
@testable import FocusNgaji

// MARK: - StatsCalculator

struct StatsCalculatorTests {
    private let calendar = makeRuleCalendar()
    private let catA = UUID()
    private let catB = UUID()

    /// 2026-12-01 09:00 UTC and friends.
    private func date(_ hour: Int, day: Int = 1, month: Int = 12) -> Date {
        calendar.date(
            from: DateComponents(year: 2026, month: month, day: day, hour: hour)
        )!
    }

    @Test func daySummaryAggregatesFinishedSessionsOnly() {
        let completed = makeRuleSession(
            categoryID: catA,
            startDate: date(9),
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(9).addingTimeInterval(25 * 60),
            elapsedSeconds: 25 * 60
        )
        let stopped = makeRuleSession(
            categoryID: catB,
            startDate: date(10),
            status: .stopped,
            stopReason: .userStopped,
            completedDate: date(10).addingTimeInterval(5 * 60),
            elapsedSeconds: 5 * 60
        )
        let running = makeRuleSession(
            categoryID: catA,
            startDate: date(11),
            status: .running,
            elapsedSeconds: 60
        )

        let summary = StatsCalculator.summary(
            in: [completed, stopped, running],
            period: .day,
            containing: date(15),
            calendar: calendar
        )

        #expect(summary.sessionCount == 2) // the running session is excluded
        #expect(summary.focusedSeconds == 30 * 60)
        #expect(summary.fullTomatoes == 1)
        #expect(summary.yellowTomatoes == 1)
        #expect(summary.totalTomatoes == 2)
        #expect(summary.secondsByCategory[catA] == 25 * 60)
        #expect(summary.secondsByCategory[catB] == 5 * 60)
    }

    @Test func sessionsOutsideThePeriodAreNotCounted() {
        let previousDay = makeRuleSession(
            categoryID: catA,
            startDate: date(9, day: 30, month: 11),
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(9, day: 30, month: 11).addingTimeInterval(25 * 60),
            elapsedSeconds: 25 * 60
        )

        let summary = StatsCalculator.summary(
            in: [previousDay],
            period: .day,
            containing: date(15),
            calendar: calendar
        )

        #expect(summary.sessionCount == 0)
        #expect(summary.focusedSeconds == 0)
        #expect(summary.totalTomatoes == 0)
    }

    @Test func manualEntryIsAttributedToTheDayItDescribes() {
        // Logged at 00:10 on Dec 1 for a session that ran the previous
        // evening: `completedDate` decides the bucket, so it lands on Dec 1.
        let entry = makeRuleSession(
            categoryID: catA,
            startDate: date(23, day: 30, month: 11),
            isManual: true,
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(0).addingTimeInterval(10 * 60),
            elapsedSeconds: 40 * 60
        )

        let summary = StatsCalculator.summary(
            in: [entry],
            period: .day,
            containing: date(12),
            calendar: calendar
        )

        #expect(summary.sessionCount == 1)
        #expect(summary.focusedSeconds == 40 * 60)
        #expect(summary.fullTomatoes == 1)
    }

    @Test func weekSummaryCountsEveryDayOfTheWeek() {
        let tuesday = makeRuleSession(
            categoryID: catA,
            startDate: date(9, day: 1),
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(9, day: 1).addingTimeInterval(25 * 60),
            elapsedSeconds: 25 * 60
        )
        let thursday = makeRuleSession(
            categoryID: catB,
            startDate: date(9, day: 3),
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(9, day: 3).addingTimeInterval(25 * 60),
            elapsedSeconds: 25 * 60
        )
        let nextWeek = makeRuleSession(
            categoryID: catA,
            startDate: date(9, day: 8),
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(9, day: 8).addingTimeInterval(25 * 60),
            elapsedSeconds: 25 * 60
        )

        let week = StatsCalculator.summary(
            in: [tuesday, thursday, nextWeek],
            period: .week,
            containing: date(12, day: 3),
            calendar: calendar
        )

        #expect(week.sessionCount == 2)
        #expect(week.focusedSeconds == 50 * 60)

        let nextWeekSummary = StatsCalculator.summary(
            in: [tuesday, thursday, nextWeek],
            period: .week,
            containing: date(12, day: 8),
            calendar: calendar
        )
        #expect(nextWeekSummary.sessionCount == 1)
    }

    @Test func summariesProduceOneBucketPerPeriodIncludingEmptyDays() {
        let sessions = [
            makeRuleSession(
                categoryID: catA,
                startDate: date(9, day: 1),
                status: .completed,
                stopReason: .timeUp,
                completedDate: date(9, day: 1),
                elapsedSeconds: 1_500
            )
        ]

        let buckets = StatsCalculator.summaries(
            in: sessions,
            period: .day,
            from: date(0, day: 1),
            to: date(23, day: 3),
            calendar: calendar
        )

        #expect(buckets.count == 3)
        #expect(buckets.map(\.summary.sessionCount) == [1, 0, 0])
        #expect(buckets[0].summary.focusedSeconds == 1_500)
        #expect(buckets[1].summary.focusedSeconds == 0)
        #expect(buckets[0].periodStart < buckets[1].periodStart)
    }

    @Test func bucketCountIsCappedByTheSafetyRail() {
        // A range near .distantPast must produce a bounded chart, not a hang.
        let buckets = StatsCalculator.summaries(
            in: [],
            period: .day,
            from: .distantPast,
            to: date(12),
            calendar: calendar
        )

        #expect(buckets.count == StatsCalculator.maxBuckets)
        #expect(buckets.count == 1_000)
    }

    @Test func invertedRangeProducesNoBuckets() {
        let buckets = StatsCalculator.summaries(
            in: [],
            period: .day,
            from: date(12),
            to: date(0),
            calendar: calendar
        )

        #expect(buckets.isEmpty)
    }

    @Test func monthAndYearPeriodsAggregate() {
        let session = makeRuleSession(
            categoryID: catA,
            startDate: date(9),
            status: .completed,
            stopReason: .timeUp,
            completedDate: date(9),
            elapsedSeconds: 600
        )

        for period in [StatsPeriod.month, .year] {
            let summary = StatsCalculator.summary(
                in: [session],
                period: period,
                containing: date(20),
                calendar: calendar
            )
            #expect(summary.sessionCount == 1, "period \(period)")
        }
    }
}

// MARK: - TimelineBuilder

struct TimelineBuilderTests {
    private let calendar = makeRuleCalendar()
    private let catA = UUID()

    private func dayStart(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day))!
    }

    @Test func blocksIncludeOnlySessionsOverlappingTheRange() {
        let inside = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: dayStart(1).addingTimeInterval(9 * 3_600),
            status: .completed,
            stopReason: .timeUp,
            completedDate: dayStart(1).addingTimeInterval(9 * 3_600 + 1_500),
            elapsedSeconds: 1_500
        )
        let before = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: dayStart(30).addingTimeInterval(23 * 3_600),
            status: .completed,
            stopReason: .timeUp,
            completedDate: dayStart(30).addingTimeInterval(23 * 3_600 + 1_500),
            elapsedSeconds: 1_500
        )
        let running = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: dayStart(1).addingTimeInterval(10 * 3_600),
            status: .running,
            elapsedSeconds: 60
        )

        let blocks = TimelineBuilder.blocks(
            in: [inside, before, running],
            from: dayStart(1),
            to: dayStart(2),
        )

        #expect(blocks.count == 1)
        #expect(blocks[0].sessionID == inside.sessionID)
        #expect(blocks[0].focusedSeconds == 1_500)
        #expect(blocks[0].isManual == false)
    }

    @Test func blockEndPrefersCompletionThenPlannedEndThenElapsed() {
        let start = dayStart(1).addingTimeInterval(9 * 3_600)
        let completed = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: start,
            endDate: start.addingTimeInterval(1_500),
            status: .completed,
            stopReason: .timeUp,
            completedDate: start.addingTimeInterval(1_200),
            elapsedSeconds: 1_200
        )
        let stopped = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: start,
            endDate: start.addingTimeInterval(1_500),
            status: .stopped,
            stopReason: .userStopped,
            completedDate: nil,
            elapsedSeconds: 600
        )

        let blocks = TimelineBuilder.blocks(
            in: [completed, stopped],
            from: dayStart(1),
            to: dayStart(2),
        )

        #expect(blocks.first { $0.sessionID == completed.sessionID }?.end == start.addingTimeInterval(1_200))
        // No completion date: the planned end survives so the block keeps its
        // intended height even though only ten minutes were focused.
        #expect(blocks.first { $0.sessionID == stopped.sessionID }?.end == start.addingTimeInterval(1_500))
    }

    @Test func blockEndFallsBackToElapsedTime() {
        // Neither a completion date nor a planned end (e.g. a stopwatch that
        // was stopped): the block is exactly as long as the time recorded.
        let start = dayStart(1).addingTimeInterval(9 * 3_600)
        let bare = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: start,
            plannedMinutes: 0,
            isStopwatch: true,
            status: .stopped,
            stopReason: .timeUp,
            completedDate: nil,
            elapsedSeconds: 900
        )

        let blocks = TimelineBuilder.blocks(in: [bare], from: dayStart(1), to: dayStart(2))

        #expect(blocks[0].end == start.addingTimeInterval(900))
        #expect(blocks[0].focusedSeconds == 900)
    }

    @Test func blockEndNeverInvertsBeforeTheStart() {
        let start = dayStart(1).addingTimeInterval(9 * 3_600)
        let broken = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: start,
            status: .completed,
            stopReason: .timeUp,
            completedDate: start.addingTimeInterval(-600),
            elapsedSeconds: 0
        )

        let blocks = TimelineBuilder.blocks(
            in: [broken],
            from: dayStart(1),
            to: dayStart(2),
        )

        #expect(blocks.count == 1)
        #expect(blocks[0].end == start)
    }

    @Test func blocksAreSortedByStartWithDeterministicTieBreak() {
        let start = dayStart(1).addingTimeInterval(9 * 3_600)
        let lateID = UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF")!
        let earlyID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
        let later = makeRuleSession(
            sessionID: lateID,
            categoryID: catA,
            startDate: start.addingTimeInterval(3_600),
            status: .completed,
            stopReason: .timeUp,
            completedDate: start.addingTimeInterval(3_600),
            elapsedSeconds: 600
        )
        let firstTie = makeRuleSession(
            sessionID: earlyID,
            categoryID: catA,
            startDate: start,
            status: .completed,
            stopReason: .timeUp,
            completedDate: start,
            elapsedSeconds: 600
        )
        let secondTie = makeRuleSession(
            sessionID: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            categoryID: catA,
            startDate: start,
            status: .completed,
            stopReason: .timeUp,
            completedDate: start,
            elapsedSeconds: 600
        )

        let blocks = TimelineBuilder.blocks(
            in: [later, secondTie, firstTie],
            from: dayStart(1),
            to: dayStart(2),
        )

        #expect(blocks.map(\.start) == [start, start, start.addingTimeInterval(3_600)])
        #expect(blocks[0].sessionID == firstTie.sessionID)
        #expect(blocks[1].sessionID == secondTie.sessionID)
    }

    @Test func manualEntriesCarryTheirFlag() {
        let start = dayStart(1).addingTimeInterval(9 * 3_600)
        let manual = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: start,
            isManual: true,
            status: .completed,
            stopReason: .timeUp,
            completedDate: start.addingTimeInterval(1_800),
            elapsedSeconds: 1_800
        )

        let blocks = TimelineBuilder.blocks(in: [manual], from: dayStart(1), to: dayStart(2))

        #expect(blocks[0].isManual)
    }

    @Test func dayConvenienceReturnsOnlyThatDay() {
        let morning = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: dayStart(1).addingTimeInterval(8 * 3_600),
            status: .completed,
            stopReason: .timeUp,
            completedDate: dayStart(1).addingTimeInterval(8 * 3_600),
            elapsedSeconds: 600
        )
        let nextDay = makeRuleSession(
            sessionID: UUID(),
            categoryID: catA,
            startDate: dayStart(2).addingTimeInterval(8 * 3_600),
            status: .completed,
            stopReason: .timeUp,
            completedDate: dayStart(2).addingTimeInterval(8 * 3_600),
            elapsedSeconds: 600
        )

        let blocks = TimelineBuilder.blocks(in: [morning, nextDay], on: dayStart(1), calendar: calendar)

        #expect(blocks.count == 1)
        #expect(blocks[0].sessionID == morning.sessionID)
    }
}

// MARK: - StreakCalculator

struct StreakCalculatorTests {
    private let calendar = makeRuleCalendar()

    private func noon(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 12))!
    }

    private func completedSession(day: Int, categoryID: UUID = UUID()) -> FocusSession {
        makeRuleSession(
            categoryID: categoryID,
            startDate: noon(day),
            status: .completed,
            stopReason: .timeUp,
            completedDate: noon(day),
            elapsedSeconds: 1_500
        )
    }

    @Test func consecutiveCompletedDaysCountAsAStreak() {
        let sessions = [completedSession(day: 1), completedSession(day: 2), completedSession(day: 3)]

        #expect(StreakCalculator.streak(asOf: noon(3).addingTimeInterval(8 * 3_600), sessions: sessions, calendar: calendar) == 3)
    }

    @Test func todayBeingEmptyStartsTheCountFromYesterday() {
        // Gentle streak: the day is not over yet, so an empty today does not
        // zero the count — yesterday's streak is still shown.
        let sessions = [completedSession(day: 1), completedSession(day: 2), completedSession(day: 3)]

        #expect(StreakCalculator.streak(asOf: noon(4).addingTimeInterval(8 * 3_600), sessions: sessions, calendar: calendar) == 3)
    }

    @Test func aMissedDayBreaksTheStreak() {
        // Dec 1 and Dec 3 completed, Dec 2 missed: as of Dec 3 the streak is 1.
        let sessions = [completedSession(day: 1), completedSession(day: 3)]

        #expect(StreakCalculator.streak(asOf: noon(3).addingTimeInterval(8 * 3_600), sessions: sessions, calendar: calendar) == 1)
        // As of Dec 5 (today and yesterday empty) nothing is running.
        #expect(StreakCalculator.streak(asOf: noon(5), sessions: sessions, calendar: calendar) == 0)
    }

    @Test func stoppedSessionsDoNotKeepAStreakAlive() {
        let stopped = makeRuleSession(
            startDate: noon(3),
            status: .stopped,
            stopReason: .userStopped,
            completedDate: noon(3),
            elapsedSeconds: 10 * 60
        )

        #expect(!StreakCalculator.hasCompletedSession(on: noon(3), sessions: [stopped], calendar: calendar))
        #expect(StreakCalculator.streak(asOf: noon(4), sessions: [stopped], calendar: calendar) == 0)
    }

    @Test func manualEntriesCountTowardsTheStreak() {
        let manual = makeRuleSession(
            startDate: noon(3),
            isManual: true,
            status: .completed,
            stopReason: .timeUp,
            completedDate: noon(3),
            elapsedSeconds: 600
        )

        #expect(StreakCalculator.hasCompletedSession(on: noon(3), sessions: [manual], calendar: calendar))
        #expect(StreakCalculator.streak(asOf: noon(4), sessions: [manual], calendar: calendar) == 1)
    }

    @Test func completedAtMidnightBelongsToTheNextDay() {
        let midnight = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2))!
        let session = makeRuleSession(
            startDate: midnight.addingTimeInterval(-300),
            status: .completed,
            stopReason: .timeUp,
            completedDate: midnight,
            elapsedSeconds: 300
        )

        #expect(!StreakCalculator.hasCompletedSession(on: midnight.addingTimeInterval(-3_600), sessions: [session], calendar: calendar))
        #expect(StreakCalculator.hasCompletedSession(on: midnight, sessions: [session], calendar: calendar))
    }

    @Test func noSessionsMeansNoStreak() {
        #expect(StreakCalculator.streak(asOf: noon(1), sessions: [], calendar: calendar) == 0)
    }
}
