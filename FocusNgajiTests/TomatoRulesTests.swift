//
//  TomatoRulesTests.swift
//  FocusNgajiTests
//
//  Covers `TomatoRules` and `TomatoSize` (ARCHITECTURE.md §4,
//  DECISIONS.md T-01, T-02, T-06, O-01): which tomato a session earns and
//  how big it is.
//

import CoreGraphics
import Foundation
import Testing
@testable import FocusNgaji

// MARK: - Tomato outcome

struct TomatoRulesTests {

    @Test func completedSessionEarnsFullTomato() {
        let session = makeRuleSession(
            startDate: .now,
            status: .completed,
            stopReason: .timeUp,
            completedDate: .now,
            elapsedSeconds: 25 * 60
        )

        #expect(TomatoRules.outcome(for: session) == .full)
        #expect(TomatoRules.awardsTomato(session))
        #expect(!TomatoRules.isYellow(session))
    }

    @Test func shortCompletedSessionStillEarnsFullTomato() {
        // A one-minute manual entry is stored completed, so it counts (T-06).
        let session = makeRuleSession(
            startDate: .now,
            isManual: true,
            status: .completed,
            stopReason: .timeUp,
            completedDate: .now,
            elapsedSeconds: 60
        )

        #expect(TomatoRules.outcome(for: session) == .full)
    }

    @Test func stoppedSessionEarnsYellowFromFiveMinutesUp() {
        let justOver = makeRuleSession(
            startDate: .now,
            status: .stopped,
            stopReason: .userStopped,
            completedDate: .now,
            elapsedSeconds: TomatoRules.yellowThresholdSeconds
        )
        let longRun = makeRuleSession(
            startDate: .now,
            status: .stopped,
            stopReason: .userStopped,
            completedDate: .now,
            elapsedSeconds: 20 * 60
        )

        #expect(TomatoRules.outcome(for: justOver) == .partial)
        #expect(TomatoRules.outcome(for: longRun) == .partial)
        #expect(TomatoRules.isYellow(justOver))
        #expect(TomatoRules.yellowThresholdSeconds == 5 * 60)
    }

    @Test func stoppedSessionUnderFiveMinutesEarnsNothing() {
        let secondUnder = makeRuleSession(
            startDate: .now,
            status: .stopped,
            stopReason: .userStopped,
            completedDate: .now,
            elapsedSeconds: TomatoRules.yellowThresholdSeconds - 1
        )
        let quickStop = makeRuleSession(
            startDate: .now,
            status: .stopped,
            stopReason: .userStopped,
            completedDate: .now,
            elapsedSeconds: 42
        )

        #expect(TomatoRules.outcome(for: secondUnder) == .none)
        #expect(TomatoRules.outcome(for: quickStop) == .none)
        #expect(!TomatoRules.awardsTomato(secondUnder))
    }

    @Test func interruptedSessionFollowsTheSameYellowRule() {
        let interrupted = makeRuleSession(
            startDate: .now,
            status: .interrupted,
            stopReason: .interrupted,
            completedDate: .now,
            elapsedSeconds: 10 * 60
        )
        let interruptedEarly = makeRuleSession(
            startDate: .now,
            status: .interrupted,
            stopReason: .interrupted,
            completedDate: .now,
            elapsedSeconds: 60
        )

        #expect(TomatoRules.outcome(for: interrupted) == .partial)
        #expect(TomatoRules.outcome(for: interruptedEarly) == .none)
    }

    @Test func runningSessionEarnsNothingYet() {
        let running = makeRuleSession(
            startDate: .now,
            status: .running,
            elapsedSeconds: 60 * 60
        )

        #expect(TomatoRules.outcome(for: running) == .none)
    }

    @Test func stopwatchCanOnlyEarnYellowNeverFull() {
        // O-01: a stopwatch is stopped by definition, so from five minutes it
        // earns a yellow tomato and no full one, however long it ran.
        let stopwatch = makeRuleSession(
            startDate: .now,
            plannedMinutes: 0,
            isStopwatch: true,
            status: .stopped,
            stopReason: .timeUp,
            completedDate: .now,
            elapsedSeconds: 90 * 60
        )

        #expect(TomatoRules.outcome(for: stopwatch) == .partial)
    }
}

// MARK: - Size curve

struct TomatoSizeTests {

    @Test func fiveMinutesIsTheBaseSize() {
        #expect(TomatoSize.factor(forMinutes: 5) == 1)
        #expect(TomatoSize.radius(forMinutes: 5) == TomatoSize.baseRadius)
        #expect(TomatoSize.radius(forMinutes: 5) == 15)
        #expect(TomatoSize.previewDiameter(forMinutes: 5) == 34)
    }

    @Test func durationsUnderFiveMinutesUseTheBaseSize() {
        // Stopwatch (0 minutes) and anything shorter behave like the shortest
        // countdown, so the smallest tomato is always the base one.
        #expect(TomatoSize.factor(forMinutes: 0) == 1)
        #expect(TomatoSize.factor(forMinutes: 1) == 1)
        #expect(TomatoSize.factor(forMinutes: -10) == 1)
    }

    @Test func threeHoursIsAboutThreeTimesTheBase() {
        // Dzikr's curve: pow(180 / 5, 0.3) ≈ 2.93 — flattening, not linear.
        let factor = TomatoSize.factor(forMinutes: 180)
        #expect(abs(factor - 2.93) < 0.01)
        #expect(abs(TomatoSize.radius(forMinutes: 180) - 15 * 2.93) < 0.2)
    }

    @Test func curveGrowsMonotonically() {
        let minutes = [5, 10, 15, 25, 45, 90, 180]
        let factors = minutes.map { TomatoSize.factor(forMinutes: $0) }

        for (smaller, bigger) in zip(factors, factors.dropFirst()) {
            #expect(smaller < bigger)
        }
    }

    @Test func previewDiameterScalesWithRadius() {
        // The picker preview and the pile tomato share one curve.
        for minutes in [5, 25, 60, 180] {
            let ratio = TomatoSize.previewDiameter(forMinutes: minutes)
                / TomatoSize.radius(forMinutes: minutes)
            #expect(abs(ratio - TomatoSize.basePreviewDiameter / TomatoSize.baseRadius) < 0.0001)
        }
    }
}
