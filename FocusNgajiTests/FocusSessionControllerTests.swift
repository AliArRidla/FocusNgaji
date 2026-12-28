//
//  FocusSessionControllerTests.swift
//  FocusNgajiTests
//
//  Covers the session engine (ARCHITECTURE.md §5, DECISIONS.md P-02, S-06,
//  S-09, T-03, T-07): starting and stopping a countdown, completion firing
//  once and awarding one tomato, the Live Activity end signal, and
//  launch/foreground reconciliation with AlarmKit.
//
//  AlarmKit, the clock, the calendar, and UserDefaults are fakes, so no test
//  touches a real alarm or waits for a timer.
//

import Foundation
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import FocusNgaji

// MARK: - Fakes

/// Records what the engine asks of AlarmKit and lets tests play AlarmKit's part.
final class FakeAlarmScheduler: AlarmScheduling {
    struct ScheduleCall {
        let alarmID: UUID
        let duration: TimeInterval
        let metadata: FocusAlarmMetadata
        let tintHex: String
    }

    var onAlarmUpdate: (@MainActor ([UUID]) -> Void)?

    var authorizationResult: Result<Bool, Error> = .success(true)
    var scheduleError: Error?
    private(set) var authorizationRequests = 0
    private(set) var scheduleCalls: [ScheduleCall] = []
    private(set) var cancelledIDs: [UUID] = []
    private(set) var observingStarted = false
    var scheduledIDs: Set<UUID> = []

    func ensureAuthorization() async throws -> Bool {
        authorizationRequests += 1
        return try authorizationResult.get()
    }

    func schedule(
        alarmID: UUID,
        duration: TimeInterval,
        metadata: FocusAlarmMetadata,
        tintHex: String
    ) async throws {
        if let scheduleError { throw scheduleError }
        scheduleCalls.append(
            ScheduleCall(alarmID: alarmID, duration: duration, metadata: metadata, tintHex: tintHex)
        )
        scheduledIDs.insert(alarmID)
    }

    func cancelOrStop(id: UUID) {
        cancelledIDs.append(id)
        scheduledIDs.remove(id)
    }

    func isScheduled(id: UUID) -> Bool {
        scheduledIDs.contains(id)
    }

    func allAlarmIDs() -> [UUID] {
        Array(scheduledIDs)
    }

    func startObserving() {
        observingStarted = true
    }

    /// Simulates an AlarmKit alarm-list update with the alarms still held.
    func emitAlarmUpdate(_ ids: [UUID]) {
        scheduledIDs = Set(ids)
        onAlarmUpdate?(ids)
    }

    /// Simulates AlarmKit dropping a single alarm (dismissed alert, cancelled).
    func dropAlarm(_ id: UUID) {
        scheduledIDs.remove(id)
    }
}

/// A clock tests can move by hand.
final class TestClock {
    private(set) var now: Date

    init(_ now: Date) {
        self.now = now
    }

    func advance(by seconds: TimeInterval) {
        now = now.addingTimeInterval(seconds)
    }
}

// MARK: - Harness

private struct SessionHarness {
    let container: ModelContainer
    let context: ModelContext
    let category: FocusCategory
    let scheduler: FakeAlarmScheduler
    let defaults: UserDefaults
    let suiteName: String
    let clock: TestClock
    let controller: FocusSessionController
    let start: Date

    func cleanup() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func sessions() throws -> [FocusSession] {
        try context.fetch(FetchDescriptor<FocusSession>(sortBy: [SortDescriptor(\.startDate)]))
    }

    /// Inserts a `running` session that started `minutesAgo` before `start`
    /// and, unless told otherwise, leaves its alarm registered with AlarmKit.
    @discardableResult
    func insertRunningSession(
        startedMinutesAgo: Int,
        minutes: Int = 25,
        isStopwatch: Bool = false,
        alarmScheduled: Bool = true
    ) throws -> FocusSession {
        let startDate = start.addingTimeInterval(-TimeInterval(startedMinutesAgo * 60))
        let session = FocusSession(
            categoryID: category.id,
            startDate: startDate,
            endDate: isStopwatch ? nil : startDate.addingTimeInterval(TimeInterval(minutes * 60)),
            plannedMinutes: isStopwatch ? 0 : minutes,
            isStopwatch: isStopwatch
        )
        context.insert(session)
        try context.save()
        if alarmScheduled {
            scheduler.scheduledIDs.insert(session.sessionID)
        }
        return session
    }
}

private let harnessStart = Date(timeIntervalSince1970: 1_700_000_000)

private func makeSessionHarness() throws -> SessionHarness {
    let container = try makeInMemoryContainer()
    let context = container.mainContext
    let category = FocusCategory(name: "Tilawah", colorHex: "#EE7D2B")
    context.insert(category)
    try context.save()

    let scheduler = FakeAlarmScheduler()
    let (defaults, suiteName) = try makeIsolatedDefaults()
    let clock = TestClock(harnessStart)
    let controller = FocusSessionController(
        alarmScheduler: scheduler,
        defaults: defaults,
        calendar: makeRuleCalendar(),
        now: { clock.now }
    )
    controller.configure(modelContext: context)

    return SessionHarness(
        container: container,
        context: context,
        category: category,
        scheduler: scheduler,
        defaults: defaults,
        suiteName: suiteName,
        clock: clock,
        controller: controller,
        start: harnessStart
    )
}

// MARK: - Start

struct FocusSessionControllerStartTests {

    @Test func startSchedulesAlarmInsertsRunningSessionAndShowsFocusScreen() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }

        await h.controller.start(category: h.category, minutes: 25)

        #expect(h.controller.phase == .focused)
        #expect(h.controller.isFocusScreenVisible)
        #expect(h.controller.errorMessage == nil)
        #expect(h.controller.remainingSeconds == 25 * 60)
        #expect(h.controller.canStopByHold)
        #expect(h.scheduler.observingStarted)

        #expect(h.scheduler.scheduleCalls.count == 1)
        let call = try #require(h.scheduler.scheduleCalls.first)
        #expect(call.duration == 25 * 60)
        #expect(call.tintHex == "#EE7D2B")
        #expect(call.metadata.sessionID == call.alarmID)
        #expect(call.metadata.categoryID == h.category.id)
        #expect(call.metadata.categoryName == "Tilawah")
        #expect(call.metadata.categoryColorHex == "#EE7D2B")
        #expect(call.metadata.plannedMinutes == 25)
        #expect(call.metadata.completedToday == 0)
        #expect(call.metadata.focusedMinutesToday == 0)
        #expect(h.scheduler.scheduledIDs == [call.alarmID])

        let sessions = try h.sessions()
        #expect(sessions.count == 1)
        let session = try #require(sessions.first)
        #expect(h.controller.activeSession?.sessionID == session.sessionID)
        #expect(session.sessionID == call.alarmID)
        #expect(session.categoryID == h.category.id)
        #expect(session.startDate == h.start)
        #expect(session.endDate == h.start.addingTimeInterval(25 * 60))
        #expect(session.plannedMinutes == 25)
        #expect(session.isStopwatch == false)
        #expect(session.isManual == false)
        #expect(session.status == .running)
        #expect(session.stopReason == nil)
        #expect(session.completedDate == nil)
        #expect(session.elapsedSeconds == 0)
        #expect(session.tomatoSpawned == false)
    }

    @Test func startWithoutAlarmAuthorizationReportsAnErrorAndStartsNothing() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        h.scheduler.authorizationResult = .success(false)

        await h.controller.start(category: h.category, minutes: 25)

        #expect(h.controller.phase == .idle)
        #expect(h.controller.isFocusScreenVisible == false)
        #expect(h.controller.errorMessage?.contains("Alarm access") == true)
        #expect(h.scheduler.authorizationRequests == 1)
        #expect(h.scheduler.scheduleCalls.isEmpty)
        #expect(try h.sessions().isEmpty)
        #expect(h.controller.activeSession == nil)
    }

    @Test func startWhenAuthorizationThrowsReportsTheError() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        h.scheduler.authorizationResult = .failure(NSError(domain: "test", code: 1))

        await h.controller.start(category: h.category, minutes: 25)

        #expect(h.controller.phase == .idle)
        #expect(h.controller.errorMessage?.contains("Could not start the focus session") == true)
        #expect(h.scheduler.scheduleCalls.isEmpty)
        #expect(try h.sessions().isEmpty)
    }

    @Test func startWhenSchedulingFailsLeavesNoSessionBehind() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        h.scheduler.scheduleError = NSError(domain: "test", code: 2)

        await h.controller.start(category: h.category, minutes: 25)

        #expect(h.controller.phase == .idle)
        #expect(h.controller.errorMessage?.contains("Could not start the focus session") == true)
        #expect(h.controller.activeSession == nil)
        #expect(try h.sessions().isEmpty)
    }

    @Test func startWithZeroMinutesExplainsStopwatchIsNotAvailableYet() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }

        await h.controller.start(category: h.category, minutes: 0)

        #expect(h.controller.phase == .idle)
        #expect(h.controller.errorMessage?.contains("Stopwatch") == true)
        #expect(h.scheduler.authorizationRequests == 0)
        #expect(h.scheduler.scheduleCalls.isEmpty)
        #expect(try h.sessions().isEmpty)
    }

    @Test func startWhileASessionIsRunningIsIgnored() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let first = try #require(h.controller.activeSession)

        await h.controller.start(category: h.category, minutes: 10)

        #expect(h.scheduler.scheduleCalls.count == 1)
        #expect(try h.sessions().count == 1)
        #expect(h.controller.activeSession?.sessionID == first.sessionID)
        #expect(h.controller.remainingSeconds == 25 * 60)
    }

    @Test func startBeforeConfigureReportsAnError() async throws {
        let scheduler = FakeAlarmScheduler()
        let controller = FocusSessionController(alarmScheduler: scheduler)

        await controller.start(category: FocusCategory(name: "Tilawah"), minutes: 25)

        #expect(controller.phase == .idle)
        #expect(controller.errorMessage?.contains("Could not start the focus session") == true)
        #expect(scheduler.authorizationRequests == 0)
        #expect(scheduler.scheduleCalls.isEmpty)
    }

    @Test func startSnapshotsTodaysCompletedSessionsIntoTheAlarmMetadata() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }

        let today = h.start
        let yesterday = today.addingTimeInterval(-24 * 60 * 60)
        h.context.insert(
            FocusSession(
                categoryID: h.category.id,
                startDate: today.addingTimeInterval(-3600),
                plannedMinutes: 25,
                status: .completed,
                stopReason: .timeUp,
                completedDate: today,
                elapsedSeconds: 1500,
                tomatoSpawned: true
            )
        )
        h.context.insert(
            FocusSession(
                categoryID: h.category.id,
                startDate: today.addingTimeInterval(-7200),
                plannedMinutes: 40,
                status: .completed,
                stopReason: .timeUp,
                completedDate: today.addingTimeInterval(-3600),
                elapsedSeconds: 2400,
                tomatoSpawned: true
            )
        )
        h.context.insert(
            FocusSession(
                categoryID: h.category.id,
                startDate: yesterday.addingTimeInterval(-900),
                plannedMinutes: 15,
                status: .completed,
                stopReason: .timeUp,
                completedDate: yesterday,
                elapsedSeconds: 900,
                tomatoSpawned: true
            )
        )
        h.context.insert(
            FocusSession(
                categoryID: h.category.id,
                startDate: today.addingTimeInterval(-900),
                plannedMinutes: 25,
                status: .stopped,
                stopReason: .userStopped,
                completedDate: today,
                elapsedSeconds: 600
            )
        )
        try h.context.save()

        await h.controller.start(category: h.category, minutes: 25)

        let metadata = try #require(h.scheduler.scheduleCalls.first?.metadata)
        #expect(metadata.completedToday == 2)
        #expect(metadata.focusedMinutesToday == 65)
    }
}

// MARK: - Stop

struct FocusSessionControllerStopTests {

    @Test func stopByUserFreezesElapsedTimeAndCancelsTheAlarm() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)

        h.clock.advance(by: 10 * 60)
        h.controller.stopByUser()

        #expect(session.status == .stopped)
        #expect(session.stopReason == .userStopped)
        #expect(session.completedDate == h.start.addingTimeInterval(600))
        #expect(session.elapsedSeconds == 600)
        #expect(session.tomatoSpawned == false)
        #expect(TomatoRules.outcome(for: session) == .partial)
        #expect(h.scheduler.cancelledIDs == [session.sessionID])
        #expect(h.scheduler.scheduledIDs.isEmpty)
        #expect(h.controller.phase == .idle)
        #expect(h.controller.activeSession == nil)
        #expect(h.controller.remainingSeconds == 0)
        #expect(h.controller.isFocusScreenVisible == false)
    }

    @Test func stopUnderFiveMinutesStillRecordsElapsedTimeButEarnsNoTomato() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)

        h.clock.advance(by: 3 * 60)
        h.controller.stopByUser()

        #expect(session.status == .stopped)
        #expect(session.stopReason == .userStopped)
        #expect(session.elapsedSeconds == 180)
        #expect(TomatoRules.outcome(for: session) == .none)
    }

    @Test func stopWithoutAnActiveSessionDoesNothing() throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }

        h.controller.stopByUser()

        #expect(h.scheduler.cancelledIDs.isEmpty)
        #expect(h.controller.phase == .idle)
        #expect(h.controller.activeSession == nil)
    }

    @Test func stopAtZeroAfterTheAlarmWasDismissedDoesNotOverwriteCompletion() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        var completions = 0
        h.controller.onSessionCompleted = { _ in completions += 1 }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        h.clock.advance(by: 25 * 60)
        h.scheduler.dropAlarm(session.sessionID)

        h.controller.stopByUser()

        #expect(session.status == .completed)
        #expect(session.stopReason == .timeUp)
        #expect(session.elapsedSeconds == 1500)
        #expect(completions == 1)
        #expect(h.scheduler.cancelledIDs.isEmpty)
    }

    @Test func stopAtZeroWhileTheAlarmIsStillRingingLeavesCompletionToAlarmKit() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        h.clock.advance(by: 25 * 60)

        h.controller.stopByUser()

        #expect(session.status == .running)
        #expect(h.controller.phase == .focused)
        #expect(h.controller.remainingSeconds == 0)
        #expect(h.controller.canStopByHold == false)
        #expect(h.scheduler.cancelledIDs.isEmpty)

        // The user stops the ringing alarm.
        h.scheduler.emitAlarmUpdate([])

        #expect(session.status == .completed)
        #expect(session.stopReason == .timeUp)
        #expect(session.elapsedSeconds == 1500)
        #expect(session.tomatoSpawned == true)
    }
}

// MARK: - Completion & interruption

struct FocusSessionControllerCompletionTests {

    @Test func completeWhenTheCountdownEndsAndTheAlarmIsGoneAwardsOneTomato() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        var completed: [FocusSession] = []
        h.controller.onSessionCompleted = { completed.append($0) }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        h.clock.advance(by: 25 * 60)
        h.scheduler.dropAlarm(session.sessionID)

        await h.controller.reconcile()

        #expect(session.status == .completed)
        #expect(session.stopReason == .timeUp)
        #expect(session.completedDate == h.start.addingTimeInterval(1500))
        #expect(session.elapsedSeconds == 1500)
        #expect(session.tomatoSpawned == true)
        #expect(TomatoRules.outcome(for: session) == .full)
        #expect(completed.map(\.sessionID) == [session.sessionID])
        #expect(h.controller.phase == .idle)
        #expect(h.controller.activeSession == nil)

        // A repeated reconcile or stray alarm update is a no-op: completing
        // again must not award a second tomato.
        await h.controller.reconcile()
        h.controller.handleAlarmUpdate([])
        #expect(completed.count == 1)
        #expect(h.scheduler.scheduleCalls.count == 1)
        #expect(h.scheduler.cancelledIDs.isEmpty)
    }

    @Test func completeWhileTheAlarmIsStillRingingWaitsForTheUserToStopIt() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        var completed: [FocusSession] = []
        h.controller.onSessionCompleted = { completed.append($0) }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        // Well past endDate, the alarm is still alerting.
        h.clock.advance(by: 40 * 60)

        await h.controller.reconcile()

        #expect(session.status == .running)
        #expect(h.controller.phase == .focused)
        #expect(h.controller.remainingSeconds == 0)
        #expect(h.controller.canStopByHold == false)
        #expect(session.tomatoSpawned == false)
        #expect(completed.isEmpty)

        // The user stops the ringing alarm.
        h.scheduler.emitAlarmUpdate([])

        #expect(session.status == .completed)
        #expect(session.stopReason == .timeUp)
        #expect(session.completedDate == h.start.addingTimeInterval(40 * 60))
        #expect(session.elapsedSeconds == 1500)
        #expect(session.tomatoSpawned == true)
        #expect(completed.map(\.sessionID) == [session.sessionID])
        #expect(h.controller.phase == .idle)
    }

    @Test func alarmGoingAwayMidSessionMarksTheSessionInterrupted() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        var completed: [FocusSession] = []
        h.controller.onSessionCompleted = { completed.append($0) }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        h.clock.advance(by: 10 * 60)

        h.scheduler.emitAlarmUpdate([])

        #expect(session.status == .interrupted)
        #expect(session.stopReason == .interrupted)
        #expect(session.completedDate == h.start.addingTimeInterval(600))
        #expect(session.elapsedSeconds == 600)
        #expect(session.tomatoSpawned == false)
        #expect(TomatoRules.outcome(for: session) == .partial)
        #expect(completed.isEmpty)
        #expect(h.controller.phase == .idle)
        #expect(h.controller.activeSession == nil)
    }

    @Test func reconcileWithTheAlarmGoneBeforeEndDateInterruptsTheSession() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        h.clock.advance(by: 4 * 60)
        h.scheduler.dropAlarm(session.sessionID)

        await h.controller.reconcile()

        #expect(session.status == .interrupted)
        #expect(session.stopReason == .interrupted)
        #expect(session.elapsedSeconds == 240)
        #expect(TomatoRules.outcome(for: session) == .none)
        #expect(h.controller.phase == .idle)
    }

    @Test func alarmUpdateDuringTheStartGracePeriodIsIgnored() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)

        h.clock.advance(by: 1)
        h.controller.handleAlarmUpdate([])

        #expect(session.status == .running)
        #expect(h.controller.phase == .focused)

        h.clock.advance(by: 1)
        h.controller.handleAlarmUpdate([])

        #expect(session.status == .interrupted)
        #expect(session.elapsedSeconds == 2)
    }

    @Test func alarmUpdateListingTheActiveAlarmKeepsTheSessionRunning() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        h.clock.advance(by: 5 * 60)

        h.controller.handleAlarmUpdate([session.sessionID, UUID()])

        #expect(session.status == .running)
        #expect(h.controller.phase == .focused)
        #expect(h.controller.activeSession?.sessionID == session.sessionID)
    }
}

// MARK: - End from the Live Activity

struct FocusEndIntentSignalTests {

    @Test func endFromLiveActivityStopsTheSessionAtTheTapTime() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        let alarmID = session.sessionID

        // End is tapped at minute 9; the engine notices at minute 10.
        FocusEndSignal.record(sessionID: alarmID, at: h.start.addingTimeInterval(9 * 60), in: h.defaults)
        h.clock.advance(by: 10 * 60)
        h.scheduler.emitAlarmUpdate([])

        #expect(session.status == .stopped)
        #expect(session.stopReason == .userStopped)
        #expect(session.completedDate == h.start.addingTimeInterval(9 * 60))
        #expect(session.elapsedSeconds == 9 * 60)
        #expect(session.tomatoSpawned == false)
        #expect(TomatoRules.outcome(for: session) == .partial)
        #expect(FocusEndSignal.isPending(for: alarmID, in: h.defaults) == false)
        #expect(h.controller.phase == .idle)
    }

    @Test func endFromLiveActivityIsAlsoHonouredOnForegroundReconcile() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)

        FocusEndSignal.record(sessionID: session.sessionID, at: h.start.addingTimeInterval(6 * 60), in: h.defaults)
        h.clock.advance(by: 7 * 60)
        h.scheduler.dropAlarm(session.sessionID)

        await h.controller.reconcile()

        #expect(session.status == .stopped)
        #expect(session.stopReason == .userStopped)
        #expect(session.elapsedSeconds == 6 * 60)
        #expect(FocusEndSignal.isPending(for: session.sessionID, in: h.defaults) == false)
    }

    @Test func endSignalForAnotherSessionIsTreatedAsInterrupted() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        let otherSessionID = UUID()

        FocusEndSignal.record(sessionID: otherSessionID, at: h.start.addingTimeInterval(9 * 60), in: h.defaults)
        h.clock.advance(by: 10 * 60)
        h.scheduler.emitAlarmUpdate([])

        #expect(session.status == .interrupted)
        #expect(session.stopReason == .interrupted)
        #expect(session.elapsedSeconds == 600)
        // A signal for a different session is left untouched.
        #expect(FocusEndSignal.isPending(for: otherSessionID, in: h.defaults))
    }

    @Test func endSignalWithoutATimestampFallsBackToTheMomentItIsConsumed() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        h.defaults.set(session.sessionID.uuidString, forKey: FocusEndSignal.sessionIDKey)
        h.clock.advance(by: 8 * 60)
        h.scheduler.emitAlarmUpdate([])

        #expect(session.status == .stopped)
        #expect(session.stopReason == .userStopped)
        #expect(session.completedDate == h.start.addingTimeInterval(8 * 60))
        #expect(session.elapsedSeconds == 8 * 60)
        #expect(h.defaults.object(forKey: FocusEndSignal.sessionIDKey) == nil)
        #expect(h.defaults.object(forKey: FocusEndSignal.requestedAtKey) == nil)
    }

    @Test func recordAndConsumeRoundTripClearsBothKeys() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let sessionID = UUID()
        let tappedAt = Date(timeIntervalSince1970: 1_700_000_540)

        FocusEndSignal.record(sessionID: sessionID, at: tappedAt, in: defaults)
        #expect(FocusEndSignal.isPending(for: sessionID, in: defaults))

        let consumed = FocusEndSignal.consume(
            for: sessionID,
            fallback: tappedAt.addingTimeInterval(60),
            in: defaults
        )

        #expect(consumed == tappedAt)
        #expect(FocusEndSignal.isPending(for: sessionID, in: defaults) == false)
        #expect(defaults.object(forKey: FocusEndSignal.requestedAtKey) == nil)
        #expect(FocusEndSignal.consume(for: sessionID, fallback: tappedAt, in: defaults) == nil)
    }
}

// MARK: - Restore & reconcile

struct FocusSessionControllerRestoreTests {

    @Test func restoreWithTheAlarmStillScheduledKeepsTheSessionRunning() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        let session = try h.insertRunningSession(startedMinutesAgo: 10)

        await h.controller.restoreActiveSession()

        #expect(h.controller.phase == .focused)
        #expect(h.controller.isFocusScreenVisible)
        #expect(h.controller.activeSession?.sessionID == session.sessionID)
        #expect(h.controller.remainingSeconds == 15 * 60)
        #expect(session.status == .running)
        #expect(session.tomatoSpawned == false)
        #expect(h.scheduler.cancelledIDs.isEmpty)
    }

    @Test func restoreAfterEndDateWithTheAlarmStillRingingWaitsForTheUserToStopIt() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        var completed: [FocusSession] = []
        h.controller.onSessionCompleted = { completed.append($0) }
        let session = try h.insertRunningSession(startedMinutesAgo: 30)

        await h.controller.restoreActiveSession()

        #expect(h.controller.phase == .focused)
        #expect(h.controller.remainingSeconds == 0)
        #expect(session.status == .running)
        #expect(session.tomatoSpawned == false)
        #expect(h.scheduler.cancelledIDs.isEmpty)
        #expect(completed.isEmpty)

        h.scheduler.emitAlarmUpdate([])

        #expect(session.status == .completed)
        #expect(session.stopReason == .timeUp)
        #expect(session.completedDate == h.start)
        #expect(session.elapsedSeconds == 1500)
        #expect(session.tomatoSpawned == true)
        #expect(completed.count == 1)
        #expect(h.controller.phase == .idle)
    }

    @Test func restoreWithTheAlarmGoneAfterEndDateCompletesTheSession() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        var completed: [FocusSession] = []
        h.controller.onSessionCompleted = { completed.append($0) }
        let session = try h.insertRunningSession(startedMinutesAgo: 30, alarmScheduled: false)

        await h.controller.restoreActiveSession()

        #expect(session.status == .completed)
        #expect(session.stopReason == .timeUp)
        #expect(session.completedDate == h.start)
        #expect(session.elapsedSeconds == 1500)
        #expect(session.tomatoSpawned == true)
        #expect(completed.map(\.sessionID) == [session.sessionID])
        #expect(h.controller.phase == .idle)
        #expect(h.controller.activeSession == nil)
    }

    @Test func restoreWithTheAlarmGoneBeforeEndDateInterruptsTheSession() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        var completed: [FocusSession] = []
        h.controller.onSessionCompleted = { completed.append($0) }
        let session = try h.insertRunningSession(startedMinutesAgo: 10, alarmScheduled: false)

        await h.controller.restoreActiveSession()

        #expect(session.status == .interrupted)
        #expect(session.stopReason == .interrupted)
        #expect(session.completedDate == h.start)
        #expect(session.elapsedSeconds == 600)
        #expect(session.tomatoSpawned == false)
        #expect(TomatoRules.outcome(for: session) == .partial)
        #expect(completed.isEmpty)
        #expect(h.controller.phase == .idle)
        #expect(h.controller.activeSession == nil)
    }

    @Test func restoreHonoursAnEndRequestEvenWhenTheAppOpensAfterEndDate() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        let session = try h.insertRunningSession(startedMinutesAgo: 50, alarmScheduled: false)
        let tappedAt = h.start.addingTimeInterval(-45 * 60)
        FocusEndSignal.record(sessionID: session.sessionID, at: tappedAt, in: h.defaults)

        await h.controller.restoreActiveSession()

        #expect(session.status == .stopped)
        #expect(session.stopReason == .userStopped)
        #expect(session.completedDate == tappedAt)
        #expect(session.elapsedSeconds == 5 * 60)
        #expect(session.tomatoSpawned == false)
        #expect(FocusEndSignal.isPending(for: session.sessionID, in: h.defaults) == false)
        #expect(h.controller.phase == .idle)
    }

    @Test func restoreWithTheAlarmGoneBeforeEndDateHonoursAnEndRequest() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        let session = try h.insertRunningSession(startedMinutesAgo: 10, alarmScheduled: false)
        let tappedAt = h.start.addingTimeInterval(-2 * 60)
        FocusEndSignal.record(sessionID: session.sessionID, at: tappedAt, in: h.defaults)

        await h.controller.restoreActiveSession()

        #expect(session.status == .stopped)
        #expect(session.stopReason == .userStopped)
        #expect(session.completedDate == tappedAt)
        #expect(session.elapsedSeconds == 8 * 60)
        #expect(FocusEndSignal.isPending(for: session.sessionID, in: h.defaults) == false)
    }

    @Test func restoreInterruptsExtraRunningSessions() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        let older = try h.insertRunningSession(startedMinutesAgo: 30)
        let active = try h.insertRunningSession(startedMinutesAgo: 10)

        await h.controller.restoreActiveSession()

        #expect(h.controller.phase == .focused)
        #expect(h.controller.activeSession?.sessionID == active.sessionID)
        #expect(h.controller.remainingSeconds == 15 * 60)
        #expect(active.status == .running)
        #expect(older.status == .interrupted)
        #expect(older.stopReason == .interrupted)
        #expect(older.completedDate == h.start)
        #expect(older.elapsedSeconds == 1500)
        #expect(older.tomatoSpawned == false)
        #expect(h.scheduler.cancelledIDs == [older.sessionID])
        #expect(h.scheduler.scheduledIDs == [active.sessionID])
    }

    @Test func restoreWithNoRunningSessionCancelsOrphanAlarmsAndStaysIdle() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        let orphanA = UUID()
        let orphanB = UUID()
        h.scheduler.scheduledIDs = [orphanA, orphanB]
        let completed = FocusSession(
            categoryID: h.category.id,
            startDate: h.start.addingTimeInterval(-3600),
            endDate: h.start.addingTimeInterval(-2100),
            plannedMinutes: 25,
            status: .completed,
            stopReason: .timeUp,
            completedDate: h.start.addingTimeInterval(-2100),
            elapsedSeconds: 1500,
            tomatoSpawned: true
        )
        h.context.insert(completed)
        try h.context.save()

        await h.controller.restoreActiveSession()

        #expect(h.controller.phase == .idle)
        #expect(h.controller.activeSession == nil)
        #expect(Set(h.scheduler.cancelledIDs) == [orphanA, orphanB])
        #expect(h.scheduler.scheduledIDs.isEmpty)
        #expect(completed.status == .completed)
        #expect(completed.elapsedSeconds == 1500)
    }

    @Test func restoreKeepsTheActiveAlarmAndCancelsOnlyOrphans() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        let session = try h.insertRunningSession(startedMinutesAgo: 10)
        let orphan = UUID()
        h.scheduler.scheduledIDs.insert(orphan)

        await h.controller.restoreActiveSession()

        #expect(h.controller.phase == .focused)
        #expect(h.scheduler.cancelledIDs == [orphan])
        #expect(h.scheduler.scheduledIDs == [session.sessionID])
    }

    @Test func restoreInterruptsARunningStopwatch() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        let session = try h.insertRunningSession(startedMinutesAgo: 7, isStopwatch: true, alarmScheduled: false)

        await h.controller.restoreActiveSession()

        #expect(session.status == .interrupted)
        #expect(session.stopReason == .interrupted)
        #expect(session.completedDate == h.start)
        #expect(session.elapsedSeconds == 7 * 60)
        #expect(h.controller.phase == .idle)
        #expect(h.controller.activeSession == nil)
    }

    @Test func reconcileRestoresTheSessionWhenNothingIsShownYet() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        let session = try h.insertRunningSession(startedMinutesAgo: 10)

        await h.controller.reconcile()

        #expect(h.controller.phase == .focused)
        #expect(h.controller.activeSession?.sessionID == session.sessionID)
        #expect(session.status == .running)
        #expect(h.controller.remainingSeconds == 15 * 60)
    }

    @Test func foregroundingReconcilesTheActiveSessionWithAlarmKit() async throws {
        let h = try makeSessionHarness()
        defer { h.cleanup() }
        await h.controller.start(category: h.category, minutes: 25)
        let session = try #require(h.controller.activeSession)
        h.clock.advance(by: 25 * 60)
        h.scheduler.dropAlarm(session.sessionID)

        await h.controller.handleScenePhase(.background)
        #expect(session.status == .running)

        await h.controller.handleScenePhase(.active)
        #expect(session.status == .completed)
        #expect(session.elapsedSeconds == 1500)
        #expect(session.tomatoSpawned == true)
        #expect(h.controller.phase == .idle)
    }
}
