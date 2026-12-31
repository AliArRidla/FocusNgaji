//
//  SessionFlowTests.swift
//  FocusNgajiTests
//
//  Covers `SessionClock`, `BreakPlanner`, and `ManualEntryFactory`
//  (ARCHITECTURE.md §4, DECISIONS.md T-03, S-03, S-05, S-07, T-06): effective
//  focused time, long breaks landing on schedule, and the "+" form storing a
//  real completed session.
//

import Foundation
import Testing
@testable import FocusNgaji

// MARK: - SessionClock

struct SessionClockTests {

    @Test func focusedSecondsAddsTimeSinceTheCurrentRunBegan() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        // An earlier stretch recorded 10 minutes; the current run began
        // 4 minutes ago and it is now 4 minutes in.
        let focused = SessionClock.focusedSeconds(
            recorded: 10 * 60,
            runningSince: start.addingTimeInterval(4 * 60),
            now: start.addingTimeInterval(8 * 60)
        )

        #expect(focused == 14 * 60)
    }

    @Test func sessionWithoutARunInProgressReportsOnlyRecordedTime() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let focused = SessionClock.focusedSeconds(recorded: 300, runningSince: nil, now: now)

        #expect(focused == 300)
    }

    @Test func clockRunningBackwardsDoesNotGoNegative() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let focused = SessionClock.focusedSeconds(
            recorded: 60,
            runningSince: now.addingTimeInterval(120),
            now: now
        )

        #expect(focused == 60)
    }

    @Test func finishedSessionIgnoresRunningSince() {
        let session = makeRuleSession(
            startDate: .now,
            status: .completed,
            stopReason: .timeUp,
            completedDate: .now,
            elapsedSeconds: 1_500
        )
        let focused = SessionClock.focusedSeconds(
            for: session,
            runningSince: .now.addingTimeInterval(999),
            now: .now
        )

        #expect(focused == 1_500)
    }

    @Test func plannedSecondsIsNilForStopwatch() {
        let countdown = makeRuleSession(startDate: .now, plannedMinutes: 25)
        let stopwatch = makeRuleSession(
            startDate: .now,
            plannedMinutes: 0,
            isStopwatch: true,
            status: .stopped,
            stopReason: .timeUp,
            elapsedSeconds: 100
        )

        #expect(SessionClock.plannedSeconds(for: countdown) == 25 * 60)
        #expect(SessionClock.plannedSeconds(for: stopwatch) == nil)
    }

    @Test func remainingSecondsRoundsUpSoTheTimerStartsFull() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let session = makeRuleSession(
            startDate: now,
            endDate: now.addingTimeInterval(25 * 60 - 0.5),
            status: .running
        )

        #expect(SessionClock.remainingSeconds(for: session, now: now) == 25 * 60)
    }

    @Test func remainingSecondsNeverGoesNegative() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let session = makeRuleSession(
            startDate: now.addingTimeInterval(-600),
            endDate: now.addingTimeInterval(-300),
            status: .stopped,
            stopReason: .userStopped,
            completedDate: now.addingTimeInterval(-300),
            elapsedSeconds: 300
        )

        #expect(SessionClock.remainingSeconds(for: session, now: now) == 0)
    }

    @Test func stopwatchesHaveNoRemainingSeconds() {
        let session = makeRuleSession(
            startDate: .now,
            plannedMinutes: 0,
            isStopwatch: true,
            status: .running
        )

        #expect(SessionClock.remainingSeconds(for: session) == nil)
    }

    @Test func elapsedSecondsAtTheEndIsTimeSinceStartCappedAtThePlannedLength() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let session = makeRuleSession(
            startDate: start,
            endDate: start.addingTimeInterval(25 * 60),
            plannedMinutes: 25,
            status: .running
        )

        #expect(SessionClock.elapsedSeconds(for: session, endedAt: start.addingTimeInterval(600)) == 600)
        #expect(SessionClock.elapsedSeconds(for: session, endedAt: start.addingTimeInterval(25 * 60)) == 25 * 60)
        // An alarm left ringing past the end does not add extra focus time.
        #expect(SessionClock.elapsedSeconds(for: session, endedAt: start.addingTimeInterval(40 * 60)) == 25 * 60)
    }

    @Test func elapsedSecondsIsNeverNegative() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let session = makeRuleSession(
            startDate: start,
            endDate: start.addingTimeInterval(25 * 60),
            plannedMinutes: 25,
            status: .running
        )

        #expect(SessionClock.elapsedSeconds(for: session, endedAt: start.addingTimeInterval(-30)) == 0)
    }

    @Test func elapsedSecondsForAStopwatchIsNotCapped() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let session = makeRuleSession(
            startDate: start,
            plannedMinutes: 0,
            isStopwatch: true,
            status: .running
        )

        #expect(SessionClock.elapsedSeconds(for: session, endedAt: start.addingTimeInterval(75 * 60)) == 75 * 60)
    }
}

// MARK: - BreakPlanner

struct BreakPlannerTests {

    @Test func defaultCycleOffersThreeShortBreaksThenALongOne() {
        var planner = BreakPlanner()

        #expect(planner.interval == 4)
        #expect(planner.breakAfterCompletion() == .short)
        #expect(planner.breakAfterCompletion() == .short)
        #expect(planner.breakAfterCompletion() == .short)
        #expect(planner.breakAfterCompletion() == .long)
        // The long break resets the cycle.
        #expect(planner.cycleProgress == 0)
        #expect(planner.breakAfterCompletion() == .short)
    }

    @Test func willNextBreakBeLongHintsAtTheUpcomingLongBreak() {
        var planner = BreakPlanner()

        #expect(!planner.willNextBreakBeLong)
        _ = planner.breakAfterCompletion()
        _ = planner.breakAfterCompletion()
        _ = planner.breakAfterCompletion()
        #expect(planner.willNextBreakBeLong)
        #expect(planner.cycleProgress == 3)
    }

    @Test func intervalCanBeCustomized() {
        var planner = BreakPlanner(interval: 2)

        #expect(planner.breakAfterCompletion() == .short)
        #expect(planner.breakAfterCompletion() == .long)
        #expect(planner.breakAfterCompletion() == .short)
        #expect(planner.breakAfterCompletion() == .long)
    }

    @Test func nonsensicalIntervalFallsBackToOne() {
        // A zero or negative interval would otherwise deadlock the cycle:
        // every break would be long and the count could never reset.
        var zero = BreakPlanner(interval: 0)
        let negative = BreakPlanner(interval: -3)

        #expect(zero.interval == 1)
        #expect(negative.interval == 1)
        #expect(zero.breakAfterCompletion() == .long)
    }

    @Test func restoredProgressContinuesTheCycle() {
        var planner = BreakPlanner(interval: 4, completedCount: 3)

        #expect(planner.cycleProgress == 3)
        #expect(planner.willNextBreakBeLong)
        #expect(planner.breakAfterCompletion() == .long)
        #expect(planner.cycleProgress == 0)
    }

    @Test func negativeRestoredProgressIsClamped() {
        let planner = BreakPlanner(interval: 4, completedCount: -7)

        #expect(planner.cycleProgress == 0)
    }
}

// MARK: - ManualEntryFactory

struct ManualEntryFactoryTests {

    @Test func buildsACompletedManualSession() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let categoryID = UUID()

        let session = try #require(
            ManualEntryFactory.makeSession(categoryID: categoryID, start: start, durationMinutes: 25)
        )

        #expect(session.categoryID == categoryID)
        #expect(session.startDate == start)
        #expect(session.isManual)
        #expect(session.status == .completed)
        #expect(session.stopReason == .timeUp)
        #expect(session.plannedMinutes == 25)
        #expect(session.elapsedSeconds == 25 * 60)
        #expect(session.completedDate == start.addingTimeInterval(25 * 60))
        #expect(session.endDate == start.addingTimeInterval(25 * 60))
        #expect(session.tomatoSpawned)
    }

    @Test func manualEntryCountsForStatisticsAndStreak() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let session = try #require(
            ManualEntryFactory.makeSession(categoryID: UUID(), start: start, durationMinutes: 10)
        )

        #expect(TomatoRules.outcome(for: session) == .good)
        let calendar = makeRuleCalendar()
        #expect(StreakCalculator.hasCompletedSession(on: start, sessions: [session], calendar: calendar))
    }

    @Test func rejectsEntriesUnderOneMinute() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)

        #expect(ManualEntryFactory.makeSession(categoryID: UUID(), start: start, durationMinutes: 0) == nil)
        #expect(ManualEntryFactory.makeSession(categoryID: UUID(), start: start, durationMinutes: -5) == nil)
    }

    @Test func singleMinuteEntryIsAccepted() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let session = try #require(
            ManualEntryFactory.makeSession(categoryID: UUID(), start: start, durationMinutes: 1)
        )

        #expect(session.elapsedSeconds == 60)
    }

    @Test func rejectsEntriesAboveTheDurationCeiling() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)

        #expect(ManualEntryFactory.minimumMinutes == 1)
        #expect(ManualEntryFactory.maximumMinutes == 600)
        #expect(ManualEntryFactory.makeSession(categoryID: UUID(), start: start, durationMinutes: 601) == nil)
        #expect(ManualEntryFactory.makeSession(categoryID: UUID(), start: start, durationMinutes: 10_000) == nil)

        let longest = try #require(
            ManualEntryFactory.makeSession(categoryID: UUID(), start: start, durationMinutes: 600)
        )
        #expect(longest.elapsedSeconds == 600 * 60)
        #expect(longest.plannedMinutes == 600)
    }

    // MARK: Validation (#18)

    @Test func validationAcceptsAWellFormedEntry() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let categoryID = UUID()

        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: categoryID,
                start: now.addingTimeInterval(-600),
                durationMinutes: 25,
                now: now
            ).isEmpty
        )
        // A start time exactly "now" is not in the future.
        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: categoryID,
                start: now,
                durationMinutes: 25,
                now: now
            ).isEmpty
        )
        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: categoryID,
                start: now.addingTimeInterval(-60),
                durationMinutes: ManualEntryFactory.minimumMinutes,
                now: now
            ).isEmpty
        )
        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: categoryID,
                start: now.addingTimeInterval(-60),
                durationMinutes: ManualEntryFactory.maximumMinutes,
                now: now
            ).isEmpty
        )
    }

    @Test func validationRequiresACategory() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: nil,
                start: now.addingTimeInterval(-600),
                durationMinutes: 25,
                now: now
            ) == [.missingCategory]
        )
    }

    @Test func validationRequiresAWholeDurationInsideBounds() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let categoryID = UUID()
        let start = now.addingTimeInterval(-600)

        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: categoryID,
                start: start,
                durationMinutes: nil,
                now: now
            ) == [.invalidDuration]
        )
        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: categoryID,
                start: start,
                durationMinutes: 0,
                now: now
            ) == [.invalidDuration]
        )
        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: categoryID,
                start: start,
                durationMinutes: -5,
                now: now
            ) == [.invalidDuration]
        )
        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: categoryID,
                start: start,
                durationMinutes: 601,
                now: now
            ) == [.durationTooLong]
        )
    }

    @Test func validationRejectsAFutureStart() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        #expect(
            ManualEntryFactory.validationErrors(
                categoryID: UUID(),
                start: now.addingTimeInterval(1),
                durationMinutes: 25,
                now: now
            ) == [.startInFuture]
        )
    }

    @Test func validationReportsEveryProblemAtOnce() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let errors = ManualEntryFactory.validationErrors(
            categoryID: nil,
            start: now.addingTimeInterval(60),
            durationMinutes: 0,
            now: now
        )

        #expect(errors == [.missingCategory, .invalidDuration, .startInFuture])
    }
}
