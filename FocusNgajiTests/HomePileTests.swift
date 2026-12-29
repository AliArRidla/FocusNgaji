//
//  HomePileTests.swift
//  FocusNgajiTests
//
//  Covers `TomatoPileProvider` (#14, #15): which finished sessions appear in
//  the Home pile for today / week / month, their colour (category or yellow),
//  and their size (TomatoSize from planned minutes). The SpriteKit scene,
//  haptics, and pickers are visual/hardware behaviour checked in previews and
//  on the simulator/device.
//

import CoreGraphics
import Foundation
import Testing
@testable import FocusNgaji

struct TomatoPileProviderTests {
    private let calendar = makeRuleCalendar()
    private let tilawah = UUID()
    private let hafalan = UUID()

    /// 2026-12-02 12:00 UTC by default: a Wednesday in the Monday-first week
    /// Mon 30 Nov – Sun 6 Dec 2026.
    private func date(
        year: Int = 2026,
        month: Int = 12,
        day: Int = 2,
        hour: Int = 12,
        minute: Int = 0
    ) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    private func categories() -> [FocusCategory] {
        [
            FocusCategory(id: tilawah, name: "Tilawah", colorHex: "#EE7D2B", sortOrder: 0),
            FocusCategory(id: hafalan, name: "Hafalan", colorHex: "#7C9A6E", sortOrder: 1),
        ]
    }

    private func session(
        categoryID: UUID? = nil,
        at timestamp: Date,
        plannedMinutes: Int = 25,
        elapsedSeconds: Int = 25 * 60,
        isStopwatch: Bool = false,
        isManual: Bool = false,
        status: SessionStatus = .completed,
        stopReason: StopReason? = .timeUp
    ) -> FocusSession {
        makeRuleSession(
            categoryID: categoryID ?? tilawah,
            startDate: timestamp,
            endDate: timestamp,
            plannedMinutes: plannedMinutes,
            isStopwatch: isStopwatch,
            isManual: isManual,
            status: status,
            stopReason: stopReason,
            completedDate: timestamp,
            elapsedSeconds: elapsedSeconds
        )
    }

    // MARK: - Colour and size

    @Test func completedSessionIsAFullTomatoInCategoryColourAndPlannedSize() throws {
        let timestamp = date(hour: 9)
        let item = session(
            categoryID: hafalan,
            at: timestamp,
            plannedMinutes: 90,
            elapsedSeconds: 90 * 60
        )

        let pile = TomatoPileProvider.tomatoes(
            in: [item],
            categories: categories(),
            range: .today,
            now: date(),
            calendar: calendar
        )

        #expect(pile.count == 1)
        let tomato = try #require(pile.first)
        #expect(tomato.id == item.sessionID)
        #expect(tomato.categoryID == hafalan)
        #expect(tomato.colorHex == "#7C9A6E")
        #expect(tomato.radius == TomatoSize.radius(forMinutes: 90))
        #expect(!tomato.isYellow)
    }

    @Test func stoppedOrInterruptedSessionsAreYellowFromFiveMinutesUp() {
        let stoppedLongEnough = session(
            at: date(hour: 8),
            elapsedSeconds: 5 * 60,
            status: .stopped,
            stopReason: .userStopped
        )
        let stoppedTooShort = session(
            at: date(hour: 9),
            elapsedSeconds: 5 * 60 - 1,
            status: .stopped,
            stopReason: .userStopped
        )
        let interrupted = session(
            categoryID: hafalan,
            at: date(hour: 10),
            elapsedSeconds: 12 * 60,
            status: .interrupted,
            stopReason: .interrupted
        )
        let running = session(
            at: date(hour: 11),
            elapsedSeconds: 10 * 60,
            status: .running,
            stopReason: nil
        )

        let pile = TomatoPileProvider.tomatoes(
            in: [stoppedLongEnough, stoppedTooShort, interrupted, running],
            categories: categories(),
            range: .today,
            now: date(),
            calendar: calendar
        )

        #expect(pile.map(\.id) == [stoppedLongEnough.sessionID, interrupted.sessionID])
        #expect(pile.allSatisfy { $0.isYellow })
        #expect(pile.allSatisfy { $0.colorHex == TomatoPileProvider.yellowColorHex })
        #expect(pile[0].radius == TomatoSize.radius(forMinutes: 25))
    }

    @Test func manualEntryCountsAsAFullTomato() throws {
        let entry = session(
            categoryID: hafalan,
            at: date(hour: 9),
            plannedMinutes: 40,
            elapsedSeconds: 40 * 60,
            isManual: true
        )

        let pile = TomatoPileProvider.tomatoes(
            in: [entry],
            categories: categories(),
            range: .today,
            now: date(),
            calendar: calendar
        )

        let tomato = try #require(pile.first)
        #expect(!tomato.isYellow)
        #expect(tomato.colorHex == "#7C9A6E")
        #expect(tomato.radius == TomatoSize.radius(forMinutes: 40))
    }

    @Test func stopwatchStoppedAfterFiveMinutesIsYellowAtBaseSize() throws {
        let stoppedWatch = session(
            categoryID: hafalan,
            at: date(hour: 9),
            plannedMinutes: 0,
            elapsedSeconds: 10 * 60,
            isStopwatch: true,
            status: .stopped,
            stopReason: .userStopped
        )

        let tomato = try #require(
            TomatoPileProvider.tomatoes(
                in: [stoppedWatch],
                categories: categories(),
                range: .today,
                now: date(),
                calendar: calendar
            ).first
        )

        #expect(tomato.isYellow)
        #expect(tomato.colorHex == TomatoPileProvider.yellowColorHex)
        #expect(tomato.radius == TomatoSize.baseRadius)
    }

    @Test func missingCategoryFallsBackToTomatoOrange() throws {
        let unknownCategory = UUID()
        let item = session(categoryID: unknownCategory, at: date(hour: 9))

        let tomato = try #require(
            TomatoPileProvider.tomatoes(
                in: [item],
                categories: categories(),
                range: .today,
                now: date(),
                calendar: calendar
            ).first
        )

        #expect(tomato.categoryID == unknownCategory)
        #expect(tomato.colorHex == TomatoPileProvider.fallbackColorHex)
    }

    // MARK: - Ranges

    @Test func todayRangeKeepsOnlyTodaysTomatoes() {
        let yesterday = session(at: date(day: 1, hour: 23, minute: 59))
        let justAfterMidnight = session(at: date(day: 2, hour: 0, minute: 0))

        let pile = TomatoPileProvider.tomatoes(
            in: [yesterday, justAfterMidnight],
            categories: categories(),
            range: .today,
            now: date(),
            calendar: calendar
        )

        #expect(pile.map(\.id) == [justAfterMidnight.sessionID])
    }

    @Test func weekRangeFollowsTheCalendarWeek() {
        // Monday-first calendar: the week of Wed 2 Dec 2026 is 30 Nov – 6 Dec.
        let previousSunday = session(at: date(month: 11, day: 29, hour: 20))
        let monday = session(at: date(month: 11, day: 30, hour: 0))
        let sunday = session(at: date(day: 6, hour: 23, minute: 59))
        let nextMonday = session(at: date(day: 7, hour: 0))

        let pile = TomatoPileProvider.tomatoes(
            in: [previousSunday, monday, sunday, nextMonday],
            categories: categories(),
            range: .week,
            now: date(),
            calendar: calendar
        )

        #expect(pile.map(\.id) == [monday.sessionID, sunday.sessionID])
    }

    @Test func monthRangeFollowsTheCalendarMonth() {
        let lastMonth = session(at: date(month: 11, day: 30, hour: 23, minute: 59))
        let firstOfMonth = session(at: date(month: 12, day: 1, hour: 0))
        let lastOfMonth = session(at: date(month: 12, day: 31, hour: 23, minute: 59))
        let nextMonth = session(at: date(year: 2027, month: 1, day: 1, hour: 0))

        let pile = TomatoPileProvider.tomatoes(
            in: [lastMonth, firstOfMonth, lastOfMonth, nextMonth],
            categories: categories(),
            range: .month,
            now: date(day: 15),
            calendar: calendar
        )

        #expect(pile.map(\.id) == [firstOfMonth.sessionID, lastOfMonth.sessionID])
    }

    // MARK: - Single-session helper

    @Test func singleSessionHelperMatchesThePileOutcome() {
        let completed = session(
            categoryID: hafalan,
            at: date(hour: 9),
            plannedMinutes: 40,
            elapsedSeconds: 40 * 60
        )
        let yellow = session(
            at: date(hour: 10),
            elapsedSeconds: 6 * 60,
            status: .interrupted,
            stopReason: .interrupted
        )
        let tooShort = session(
            at: date(hour: 11),
            elapsedSeconds: 60,
            status: .stopped,
            stopReason: .userStopped
        )

        let pile = TomatoPileProvider.tomatoes(
            in: [completed, yellow, tooShort],
            categories: categories(),
            range: .today,
            now: date(),
            calendar: calendar
        )

        #expect(TomatoPileProvider.tomato(for: completed, categories: categories()) == pile.first)
        #expect(TomatoPileProvider.tomato(for: yellow, categories: categories()) == pile.last)
        #expect(TomatoPileProvider.tomato(for: tooShort, categories: categories()) == nil)
    }
}
