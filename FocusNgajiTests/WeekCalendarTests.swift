//
//  WeekCalendarTests.swift
//  FocusNgajiTests
//
//  Covers the weekly calendar (#17, #18; ARCHITECTURE.md §4, DECISIONS.md
//  T-05, T-06): `WeekTimeline` week boundaries, day clipping, and titles;
//  `DayBlockLayout` lane assignment; `CalendarFormatting` labels; and the
//  manual-entry path from saved row to calendar, statistics, streak, and pile.
//
//  All dates go through the fixed UTC Monday-first calendar from
//  `makeRuleCalendar()` unless a test needs another time zone on purpose.
//

import Foundation
import SwiftData
import Testing
@testable import FocusNgaji

// MARK: - WeekTimeline

struct WeekTimelineTests {
    private let calendar = makeRuleCalendar()
    private let catA = UUID()

    /// Date in the fixed UTC calendar; Dec 28 2026 is a Monday.
    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 0,
        _ minute: Int = 0
    ) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    private func completed(
        categoryID: UUID? = nil,
        start: Date,
        minutes: Int
    ) -> FocusSession {
        let end = start.addingTimeInterval(TimeInterval(minutes * 60))
        return makeRuleSession(
            categoryID: categoryID ?? catA,
            startDate: start,
            endDate: end,
            plannedMinutes: minutes,
            status: .completed,
            stopReason: .timeUp,
            completedDate: end,
            elapsedSeconds: minutes * 60
        )
    }

    // MARK: Week boundaries

    @Test func weekStartFindsTheMondayOfAnyDayInTheWeek() {
        let monday = date(2026, 12, 28)

        #expect(WeekTimeline.weekStart(containing: monday, calendar: calendar) == monday)
        #expect(WeekTimeline.weekStart(containing: date(2026, 12, 30, 15, 30), calendar: calendar) == monday)
        #expect(WeekTimeline.weekStart(containing: date(2027, 1, 3, 23, 59), calendar: calendar) == monday)
        #expect(WeekTimeline.weekStart(containing: date(2027, 1, 4), calendar: calendar) == date(2027, 1, 4))
    }

    @Test func weekStartRespectsACalendarWhoseWeekBeginsOnSunday() {
        var sundayFirst = calendar
        sundayFirst.firstWeekday = 1

        #expect(
            WeekTimeline.weekStart(containing: date(2026, 12, 30), calendar: sundayFirst)
                == date(2026, 12, 27)
        )
    }

    @Test func weekHasSevenDayColumnsAndAnExclusiveEnd() {
        let monday = date(2026, 12, 28)
        let week = WeekTimeline.week(containing: date(2026, 12, 30, 10), in: [], calendar: calendar)

        #expect(week.start == monday)
        #expect(week.end == date(2027, 1, 4))
        #expect(week.end == WeekTimeline.weekEnd(startingAt: monday, calendar: calendar))
        #expect(week.days.count == 7)
        #expect(
            week.days.map(\.date) == (0..<7).map {
                calendar.date(byAdding: .day, value: $0, to: monday)!
            }
        )
        #expect(week.days.allSatisfy { $0.blocks.isEmpty })
        #expect(week.sessions.isEmpty)
    }

    @Test func shiftingWeekNavigatesAcrossMonthsAndYears() {
        let monday = date(2026, 12, 28)

        #expect(WeekTimeline.shiftingWeek(monday, by: 1, calendar: calendar) == date(2027, 1, 4))
        #expect(WeekTimeline.shiftingWeek(monday, by: -1, calendar: calendar) == date(2026, 12, 21))
        #expect(WeekTimeline.shiftingWeek(monday, by: -5, calendar: calendar) == date(2026, 11, 23))
        // Any date in the week lands on the target week's start.
        #expect(
            WeekTimeline.shiftingWeek(date(2026, 12, 30, 12), by: 1, calendar: calendar)
                == date(2027, 1, 4)
        )
        // Round trip.
        let next = WeekTimeline.shiftingWeek(monday, by: 1, calendar: calendar)
        #expect(WeekTimeline.shiftingWeek(next, by: -1, calendar: calendar) == monday)
    }

    @Test func weekNormalizesANonStartDate() {
        let week = WeekTimeline.week(startingAt: date(2026, 12, 30, 14), in: [], calendar: calendar)

        #expect(week.start == date(2026, 12, 28))
        #expect(week.end == date(2027, 1, 4))
    }

    // MARK: Sessions

    @Test func weekKeepsOnlyFinishedSessionsThatOverlapIt() throws {
        let insideLeft = completed(start: date(2026, 12, 30, 9), minutes: 25)
        let insideRight = completed(start: date(2027, 1, 3, 21), minutes: 25)
        let nextWeek = completed(start: date(2027, 1, 4, 0, 5), minutes: 25)
        let previousWeek = completed(start: date(2026, 12, 27, 23), minutes: 30)
        let running = makeRuleSession(
            categoryID: catA,
            startDate: date(2026, 12, 30, 10),
            status: .running,
            elapsedSeconds: 60
        )

        let week = WeekTimeline.week(
            containing: date(2026, 12, 30, 12),
            in: [nextWeek, insideRight, running, previousWeek, insideLeft],
            calendar: calendar
        )

        #expect(week.sessions.map(\.id) == [insideLeft.sessionID, insideRight.sessionID])
        #expect(week.days[2].blocks.map(\.sessionID) == [insideLeft.sessionID])
        #expect(week.days[6].blocks.map(\.sessionID) == [insideRight.sessionID])
        #expect(week.days[0].blocks.isEmpty)
        #expect(week.sessions.contains { $0.id == running.sessionID } == false)
    }

    @Test func sessionCrossingMidnightIsClippedIntoBothDaysButListedOnce() throws {
        let start = date(2026, 12, 30, 23, 45)
        let end = date(2026, 12, 31, 0, 15)
        let late = makeRuleSession(
            categoryID: catA,
            startDate: start,
            endDate: end,
            plannedMinutes: 30,
            status: .completed,
            stopReason: .timeUp,
            completedDate: end,
            elapsedSeconds: 1_800
        )

        let week = WeekTimeline.week(containing: start, in: [late], calendar: calendar)

        #expect(week.sessions.count == 1)
        let listed = try #require(week.sessions.first)
        #expect(listed.block.start == start)
        #expect(listed.block.end == end)
        #expect(listed.block.focusedSeconds == 1_800)

        let firstDay = try #require(week.days[2].blocks.first)
        #expect(firstDay.sessionID == late.sessionID)
        #expect(firstDay.start == start)
        #expect(firstDay.end == week.days[3].date)
        #expect(firstDay.focusedSeconds == 1_800)

        let secondDay = try #require(week.days[3].blocks.first)
        #expect(secondDay.sessionID == late.sessionID)
        #expect(secondDay.start == week.days[3].date)
        #expect(secondDay.end == end)
        #expect(secondDay.focusedSeconds == 1_800)

        #expect(week.days[2].blocks.count == 1)
        #expect(week.days[3].blocks.count == 1)
        #expect(week.days.enumerated().allSatisfy { index, day in
            index == 2 || index == 3 || day.blocks.isEmpty
        })
    }

    @Test func weekSessionCarriesStatusOutcomePlannedMinutesAndManualFlag() throws {
        let completedSession = completed(start: date(2026, 12, 28, 8), minutes: 25)

        let stoppedPartialStart = date(2026, 12, 28, 10)
        let stoppedPartial = makeRuleSession(
            categoryID: catA,
            startDate: stoppedPartialStart,
            endDate: stoppedPartialStart.addingTimeInterval(25 * 60),
            plannedMinutes: 25,
            status: .stopped,
            stopReason: .userStopped,
            elapsedSeconds: 600
        )

        let stoppedNoneStart = date(2026, 12, 28, 11)
        let stoppedNone = makeRuleSession(
            categoryID: catA,
            startDate: stoppedNoneStart,
            endDate: stoppedNoneStart.addingTimeInterval(25 * 60),
            plannedMinutes: 25,
            status: .stopped,
            stopReason: .userStopped,
            elapsedSeconds: 240
        )

        let interruptedStart = date(2026, 12, 28, 12)
        let interrupted = makeRuleSession(
            categoryID: catA,
            startDate: interruptedStart,
            endDate: interruptedStart.addingTimeInterval(25 * 60),
            plannedMinutes: 25,
            status: .interrupted,
            stopReason: .interrupted,
            elapsedSeconds: 300
        )

        let manualStart = date(2026, 12, 28, 13)
        let manual = try #require(
            ManualEntryFactory.makeSession(
                categoryID: catA,
                start: manualStart,
                durationMinutes: 20
            )
        )

        let week = WeekTimeline.week(
            containing: date(2026, 12, 28, 9),
            in: [interrupted, manual, stoppedNone, completedSession, stoppedPartial],
            calendar: calendar
        )

        let byID = Dictionary(
            week.sessions.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        let completedEntry = try #require(byID[completedSession.sessionID])
        #expect(completedEntry.status == .completed)
        #expect(completedEntry.outcome == .full)
        #expect(completedEntry.plannedMinutes == 25)
        #expect(completedEntry.block.isManual == false)

        let partialEntry = try #require(byID[stoppedPartial.sessionID])
        #expect(partialEntry.status == .stopped)
        #expect(partialEntry.outcome == .partial)
        // Stopped sessions keep their planned end as the block end.
        #expect(partialEntry.block.end == stoppedPartialStart.addingTimeInterval(25 * 60))
        #expect(partialEntry.block.focusedSeconds == 600)

        let noneEntry = try #require(byID[stoppedNone.sessionID])
        #expect(noneEntry.outcome == .none)
        #expect(noneEntry.block.focusedSeconds == 240)

        let interruptedEntry = try #require(byID[interrupted.sessionID])
        #expect(interruptedEntry.status == .interrupted)
        #expect(interruptedEntry.outcome == .partial)

        let manualEntry = try #require(byID[manual.sessionID])
        #expect(manualEntry.status == .completed)
        #expect(manualEntry.outcome == .full)
        #expect(manualEntry.block.isManual)
        #expect(manualEntry.plannedMinutes == 20)
    }

    @Test func zeroLengthBlockStaysInTheDayItStartsOn() throws {
        let start = date(2026, 12, 30, 12)
        let zero = makeRuleSession(
            categoryID: catA,
            startDate: start,
            plannedMinutes: 25,
            status: .completed,
            stopReason: .timeUp,
            completedDate: start,
            elapsedSeconds: 0
        )

        let week = WeekTimeline.week(containing: start, in: [zero], calendar: calendar)

        #expect(week.sessions.count == 1)
        let block = try #require(week.days[2].blocks.first)
        #expect(block.sessionID == zero.sessionID)
        #expect(block.start == start)
        #expect(block.end == start)
    }

    // MARK: Daylight saving

    @Test func springForwardWeekStillHasSevenLocalMidnightsAndTheRightDayColumns() throws {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        newYork.firstWeekday = 2

        func local(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
            newYork.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
        }

        // US daylight saving starts on Sunday 8 March 2026 (a 23-hour day).
        let monday = local(2026, 3, 2)
        let sundayMorning = local(2026, 3, 8, 9)
        let session = makeRuleSession(
            categoryID: catA,
            startDate: sundayMorning,
            endDate: sundayMorning.addingTimeInterval(25 * 60),
            plannedMinutes: 25,
            status: .completed,
            stopReason: .timeUp,
            completedDate: sundayMorning.addingTimeInterval(25 * 60),
            elapsedSeconds: 1_500
        )

        let week = WeekTimeline.week(startingAt: monday, in: [session], calendar: newYork)

        #expect(week.days.count == 7)
        #expect(week.end == local(2026, 3, 9))
        #expect(week.days[6].date == local(2026, 3, 8))
        #expect(week.end.timeIntervalSince(week.days[6].date) == 23 * 3_600)
        #expect(week.days[6].blocks.count == 1)
        #expect(week.days[6].blocks.first?.start == sundayMorning)
        #expect(week.days.prefix(6).allSatisfy { $0.blocks.isEmpty })
    }

    // MARK: Titles

    @Test func titleFormatsSameMonthSameYearAndCrossYearWeeks() {
        let locale = Locale(identifier: "en_US_POSIX")

        #expect(
            WeekTimeline.title(forWeekStarting: date(2026, 12, 7), calendar: calendar, locale: locale)
                == "Dec 7 – 13, 2026"
        )
        #expect(
            WeekTimeline.title(forWeekStarting: date(2026, 11, 30), calendar: calendar, locale: locale)
                == "Nov 30 – Dec 6, 2026"
        )
        #expect(
            WeekTimeline.title(forWeekStarting: date(2026, 12, 28), calendar: calendar, locale: locale)
                == "Dec 28, 2026 – Jan 3, 2027"
        )
        // Any date in the week gives the same title.
        #expect(
            WeekTimeline.title(forWeekStarting: date(2026, 12, 30, 15), calendar: calendar, locale: locale)
                == "Dec 28, 2026 – Jan 3, 2027"
        )
    }
}

// MARK: - DayBlockLayout

struct DayBlockLayoutTests {
    private let calendar = makeRuleCalendar()

    private var dayStart: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 30))!
    }

    private var dayEnd: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 31))!
    }

    private func time(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(
            from: DateComponents(year: 2026, month: 12, day: 30, hour: hour, minute: minute)
        )!
    }

    private func block(
        id: UUID = UUID(),
        from start: Date,
        to end: Date
    ) -> DayBlock {
        DayBlock(
            sessionID: id,
            categoryID: UUID(),
            start: start,
            end: end,
            focusedSeconds: max(0, Int(end.timeIntervalSince(start))),
            isManual: false
        )
    }

    private func layout(_ blocks: [DayBlock]) -> [PositionedDayBlock] {
        DayBlockLayout.layout(blocks: blocks, dayStart: dayStart, dayEnd: dayEnd)
    }

    @Test func nonOverlappingBlocksEachFillTheColumnInLaneZero() throws {
        let morning = block(from: time(8), to: time(9))
        let noon = block(from: time(10), to: time(11))

        let positioned = layout([noon, morning])

        #expect(positioned.map(\.id) == [morning.id, noon.id])
        #expect(positioned.allSatisfy { $0.laneIndex == 0 && $0.laneCount == 1 })

        let first = positioned[0]
        #expect(abs(first.startFraction - 8.0 / 24.0) < 0.0001)
        #expect(abs(first.endFraction - 9.0 / 24.0) < 0.0001)

        let second = positioned[1]
        #expect(abs(second.startFraction - 10.0 / 24.0) < 0.0001)
        #expect(abs(second.endFraction - 11.0 / 24.0) < 0.0001)
    }

    @Test func touchingBlocksStayInSeparateClustersAndShareLaneZero() {
        let first = block(from: time(8), to: time(9))
        let second = block(from: time(9), to: time(10))

        let positioned = layout([second, first])

        #expect(positioned.map(\.id) == [first.id, second.id])
        #expect(positioned.allSatisfy { $0.laneIndex == 0 && $0.laneCount == 1 })
    }

    @Test func overlappingBlocksSplitTheColumnIntoEqualLanes() throws {
        let long = block(from: time(9), to: time(11))
        let short = block(from: time(9, 30), to: time(10))

        let positioned = layout([short, long])

        #expect(positioned.map(\.id) == [long.id, short.id])
        let longEntry = positioned[0]
        let shortEntry = positioned[1]
        #expect(longEntry.laneIndex == 0)
        #expect(longEntry.laneCount == 2)
        #expect(shortEntry.laneIndex == 1)
        #expect(shortEntry.laneCount == 2)
        #expect(abs(shortEntry.startFraction - 9.5 / 24.0) < 0.0001)
        #expect(abs(shortEntry.endFraction - 10.0 / 24.0) < 0.0001)
    }

    @Test func longerBlockWinsLaneZeroWhenBothStartTogether() {
        let short = block(from: time(9), to: time(9, 30))
        let long = block(from: time(9), to: time(10))

        let positioned = layout([short, long])

        #expect(positioned.map(\.id) == [long.id, short.id])
        #expect(positioned[0].laneIndex == 0)
        #expect(positioned[1].laneIndex == 1)
    }

    @Test func clusterLaneCountAppliesToEveryBlockAndLaterClustersStartOver() throws {
        let long = block(from: time(9), to: time(12))
        let firstShort = block(from: time(9, 30), to: time(10))
        let secondShort = block(from: time(10, 15), to: time(10, 45))
        let thirdShort = block(from: time(11), to: time(11, 30))
        let evening = block(from: time(13), to: time(14))

        let positioned = layout([thirdShort, evening, firstShort, long, secondShort])

        #expect(positioned.map(\.id) == [long.id, firstShort.id, secondShort.id, thirdShort.id, evening.id])

        let longEntry = positioned[0]
        let firstEntry = positioned[1]
        let secondEntry = positioned[2]
        let thirdEntry = positioned[3]
        let eveningEntry = positioned[4]

        #expect(longEntry.laneIndex == 0 && longEntry.laneCount == 2)
        #expect(firstEntry.laneIndex == 1 && firstEntry.laneCount == 2)
        // The lane freed at 10:00 is reused at 10:15 and 11:00.
        #expect(secondEntry.laneIndex == 1 && secondEntry.laneCount == 2)
        #expect(thirdEntry.laneIndex == 1 && thirdEntry.laneCount == 2)
        // The 13:00 block starts a fresh cluster.
        #expect(eveningEntry.laneIndex == 0 && eveningEntry.laneCount == 1)
    }

    @Test func containedBlockGetsItsOwnLane() {
        let outer = block(from: time(9, 15), to: time(10))
        let inner = block(from: time(9, 30), to: time(9, 45))

        let positioned = layout([inner, outer])

        #expect(positioned.map(\.id) == [outer.id, inner.id])
        #expect(positioned[0].laneIndex == 0)
        #expect(positioned[1].laneIndex == 1)
        #expect(positioned.allSatisfy { $0.laneCount == 2 })
    }

    @Test func zeroLengthBlocksAreKeptWithEqualFractions() throws {
        let zero = block(from: time(12), to: time(12))
        let positioned = layout([zero])

        let entry = try #require(positioned.first)
        #expect(positioned.count == 1)
        #expect(entry.laneIndex == 0)
        #expect(entry.laneCount == 1)
        #expect(abs(entry.startFraction - 0.5) < 0.0001)
        #expect(entry.endFraction == entry.startFraction)

        // A zero-length block inside a longer session shares its cluster.
        let inside = block(from: time(9, 30), to: time(9, 30))
        let long = block(from: time(9), to: time(10))
        let withOverlap = layout([inside, long])
        let insideEntry = try #require(withOverlap.first { $0.id == inside.id })
        #expect(insideEntry.laneIndex == 1)
        #expect(insideEntry.laneCount == 2)
        #expect(insideEntry.endFraction == insideEntry.startFraction)
        #expect(abs(insideEntry.startFraction - 9.5 / 24.0) < 0.0001)
    }

    @Test func layoutIsDeterministicRegardlessOfInputOrder() {
        let ids = (0..<4).map { index in
            UUID(uuidString: String(format: "00000000-0000-0000-0000-00000000000%d", index))!
        }
        let blocks = [
            block(id: ids[0], from: time(9), to: time(10)),
            block(id: ids[1], from: time(9, 15), to: time(10, 30)),
            block(id: ids[2], from: time(9, 45), to: time(11)),
            block(id: ids[3], from: time(11), to: time(12)),
        ]
        let reference = layout(blocks)

        let reversed = layout(blocks.reversed())
        let rotated = layout([blocks[2], blocks[0], blocks[3], blocks[1]])

        #expect(reversed == reference)
        #expect(rotated == reference)
    }

    @Test func blocksOutsideTheDayAreClampedToFractions() throws {
        let overshooting = block(
            from: dayStart.addingTimeInterval(-3_600),
            to: dayStart.addingTimeInterval(3_600)
        )
        let late = block(
            from: dayEnd.addingTimeInterval(-3_600),
            to: dayEnd.addingTimeInterval(3_600)
        )

        let positioned = layout([overshooting, late])

        let first = try #require(positioned.first { $0.id == overshooting.id })
        #expect(first.startFraction == 0)
        #expect(abs(first.endFraction - 1.0 / 24.0) < 0.0001)

        let second = try #require(positioned.first { $0.id == late.id })
        #expect(abs(second.startFraction - 23.0 / 24.0) < 0.0001)
        #expect(second.endFraction == 1)
    }

    @Test func emptyDayOrEmptyInputReturnsNothing() {
        let block = block(from: time(9), to: time(10))

        #expect(layout([]).isEmpty)
        #expect(DayBlockLayout.layout(blocks: [block], dayStart: dayStart, dayEnd: dayStart).isEmpty)
    }
}

// MARK: - CalendarFormatting

struct CalendarFormattingTests {
    private let calendar = makeRuleCalendar()
    private let locale = Locale(identifier: "en_GB")

    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 0,
        _ minute: Int = 0
    ) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    @Test func dayLabelsUseLocaleTemplates() {
        let monday = date(2026, 12, 28)

        #expect(CalendarFormatting.shortWeekday(for: monday, calendar: calendar, locale: locale) == "Mon")
        #expect(CalendarFormatting.shortDay(for: monday, calendar: calendar, locale: locale) == "Mon 28 Dec")
        #expect(CalendarFormatting.dayNumber(for: monday, calendar: calendar) == "28")
        #expect(
            CalendarFormatting.longDate(for: monday, calendar: calendar, locale: locale)
                == "Monday, 28 December 2026"
        )
    }

    @Test func timesAndRangesFollowTheLocalesShortStyle() {
        let start = date(2026, 12, 28, 9, 5)
        let end = date(2026, 12, 28, 9, 30)

        #expect(CalendarFormatting.time(for: start, calendar: calendar, locale: locale) == "09:05")
        #expect(
            CalendarFormatting.timeRange(from: start, to: end, calendar: calendar, locale: locale)
                == "09:05 – 09:30"
        )
        #expect(CalendarFormatting.hourLabel(0) == "00")
        #expect(CalendarFormatting.hourLabel(9) == "09")
        #expect(CalendarFormatting.hourLabel(21) == "21")
    }

    @Test func statusAndTomatoLabelsAreReadable() {
        #expect(CalendarFormatting.statusLabel(for: .completed) == "Completed")
        #expect(CalendarFormatting.statusLabel(for: .stopped) == "Stopped")
        #expect(CalendarFormatting.statusLabel(for: .interrupted) == "Interrupted")
        #expect(CalendarFormatting.statusLabel(for: .running) == "Running")

        #expect(CalendarFormatting.tomatoLabel(for: .full) == "Full tomato")
        #expect(CalendarFormatting.tomatoLabel(for: .partial) == "Yellow tomato")
        #expect(CalendarFormatting.tomatoLabel(for: .none) == "No tomato")
    }

    @Test func weekSummaryCombinesSessionCountAndFocusedTime() {
        #expect(CalendarFormatting.weekSummary(sessionCount: 0, focusedSeconds: 0) == "No sessions")
        #expect(CalendarFormatting.weekSummary(sessionCount: 1, focusedSeconds: 1_500) == "1 session · 25 m")
        #expect(
            CalendarFormatting.weekSummary(sessionCount: 3, focusedSeconds: 5_400)
                == "3 sessions · 1 h 30 m"
        )
    }
}

// MARK: - Manual entry end to end

struct ManualEntryCalendarTests {
    private let calendar = makeRuleCalendar()

    @Test func savedManualEntryAppearsInCalendarStatsStreakAndPile() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let category = FocusCategory(
            name: "Tilawah",
            colorHex: "#EE7D2B",
            systemImage: "book",
            sortOrder: 0
        )
        context.insert(category)
        try context.save()

        let start = calendar.date(
            from: DateComponents(year: 2026, month: 12, day: 30, hour: 9)
        )!
        let session = try #require(
            ManualEntryFactory.makeSession(
                categoryID: category.id,
                start: start,
                durationMinutes: 40
            )
        )
        context.insert(session)
        try context.save()

        let stored = try context.fetch(FetchDescriptor<FocusSession>())
        #expect(stored.count == 1)

        // Weekly calendar: one entry on Wednesday Dec 30, drawn as a manual block.
        let week = WeekTimeline.week(containing: start, in: stored, calendar: calendar)
        #expect(week.sessions.count == 1)
        let entry = try #require(week.sessions.first)
        #expect(entry.block.sessionID == session.sessionID)
        #expect(entry.block.isManual)
        #expect(entry.status == .completed)
        #expect(entry.outcome == .full)
        #expect(entry.block.focusedSeconds == 2_400)
        #expect(entry.block.start == start)
        #expect(entry.block.end == start.addingTimeInterval(2_400))
        #expect(week.days[2].blocks.map(\.sessionID) == [session.sessionID])

        // Statistics: completed session in the day's total and category breakdown.
        let summary = StatsCalculator.summary(in: stored, period: .day, containing: start, calendar: calendar)
        #expect(summary.sessionCount == 1)
        #expect(summary.focusedSeconds == 2_400)
        #expect(summary.fullTomatoes == 1)
        #expect(summary.yellowTomatoes == 0)
        #expect(summary.secondsByCategory[category.id] == 2_400)

        // Streak counts the day.
        #expect(StreakCalculator.hasCompletedSession(on: start, sessions: stored, calendar: calendar))

        // Tomato pile: one full tomato in the category colour for that day.
        let pile = TomatoPileProvider.tomatoes(
            in: stored,
            categories: [category],
            range: .today,
            now: start,
            calendar: calendar
        )
        #expect(pile.map(\.id) == [session.sessionID])
        #expect(pile.first?.colorHex == "#EE7D2B")
        #expect(pile.first?.isYellow == false)
    }
}
