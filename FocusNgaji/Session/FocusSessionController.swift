//
//  FocusSessionController.swift
//  FocusNgaji
//
//  Single source of truth for the running session: start, stop, complete,
//  restore after the app was closed, and award the tomato once
//  (ARCHITECTURE.md §5). Adapted from Dzikr Tracking with no pause
//  (DECISIONS.md S-06): a session only starts and stops. Leaving one mid-way
//  — alarm cancelled, End from the Live Activity, or the alarm missing on
//  relaunch before `endDate` — ends it as a stop (`interrupted`, or `stopped`
//  when the user ended it), treated exactly like a manual stop (T-07).
//
//  AlarmKit, the clock, the calendar, and UserDefaults are injected so the
//  state transitions can be unit-tested without a device, a store, or waiting.
//

import Foundation
import Observation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class FocusSessionController {
    enum Phase: Equatable {
        case idle
        case preparing
        case focused
    }

    private(set) var phase: Phase = .idle
    private(set) var activeSession: FocusSession?
    private(set) var remainingSeconds: Int = 0
    private(set) var errorMessage: String?

    /// Called once when a session completes (never when it is stopped).
    var onSessionCompleted: (@MainActor (FocusSession) -> Void)?

    var isFocusScreenVisible: Bool {
        phase == .focused && activeSession != nil
    }

    /// Hold-to-stop is offered while a countdown is running and not yet at
    /// zero; stopwatch sessions use a plain stop control instead (S-08).
    var canStopByHold: Bool {
        guard let session = activeSession, session.status == .running, !session.isStopwatch else {
            return false
        }
        return remainingSeconds > 0
    }

    private var modelContext: ModelContext?
    private let alarmScheduler: any AlarmScheduling
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let now: () -> Date
    private var tickerTask: Task<Void, Never>?
    private var isConfigured = false
    /// When the current run became visible to alarm updates; suppresses the
    /// first alarm list emission for a couple of seconds after starting.
    private var focusStartedAt: Date?
    private var lastAlarmCheck: Date = .distantPast

    /// - Parameters:
    ///   - alarmScheduler: AlarmKit wrapper; defaults to the real `AlarmScheduler`.
    ///   - defaults: Store for the Live Activity end signal.
    ///   - calendar: Calendar used for "today" in the Live Activity snapshot.
    ///   - now: Clock; tests inject a controllable one.
    init(
        alarmScheduler: (any AlarmScheduling)? = nil,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current,
        now: @escaping () -> Date = { Date() }
    ) {
        self.alarmScheduler = alarmScheduler ?? AlarmScheduler()
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
    }

    /// Wires the controller to the SwiftData context and starts observing
    /// AlarmKit. Call `restoreActiveSession()` once at launch afterwards.
    func configure(modelContext: ModelContext) {
        guard !isConfigured else { return }
        isConfigured = true
        self.modelContext = modelContext

        alarmScheduler.onAlarmUpdate = { [weak self] alarmIDs in
            self?.handleAlarmUpdate(alarmIDs)
        }
        alarmScheduler.startObserving()
    }

    // MARK: - Start / stop

    /// Starts a countdown session for `category` and `minutes`: requests
    /// AlarmKit authorization if needed, schedules the alarm, inserts the
    /// running `FocusSession`, and shows the focus screen.
    func start(category: FocusCategory, minutes: Int) async {
        guard phase == .idle else { return }
        guard minutes > 0 else {
            errorMessage = "Stopwatch mode is not available yet. Choose 5 minutes or more."
            return
        }
        guard let modelContext else {
            errorMessage = "Could not start the focus session."
            return
        }

        phase = .preparing
        do {
            guard try await alarmScheduler.ensureAuthorization() else {
                phase = .idle
                errorMessage = "Alarm access is required to run a focus session. You can enable it in Settings."
                return
            }

            let sessionID = UUID()
            let startDate = now()
            let duration = TimeInterval(minutes * 60)
            let endDate = startDate.addingTimeInterval(duration)
            let stats = todayStats()
            let metadata = FocusAlarmMetadata(
                sessionID: sessionID,
                categoryID: category.id,
                categoryName: category.name,
                categoryColorHex: category.colorHex,
                plannedMinutes: minutes,
                completedToday: stats.completed,
                focusedMinutesToday: stats.minutes
            )

            try await alarmScheduler.schedule(
                alarmID: sessionID,
                duration: duration,
                metadata: metadata,
                tintHex: category.colorHex
            )

            let session = FocusSession(
                sessionID: sessionID,
                categoryID: category.id,
                startDate: startDate,
                endDate: endDate,
                plannedMinutes: minutes
            )
            modelContext.insert(session)
            save()

            activeSession = session
            remainingSeconds = max(0, Int(ceil(endDate.timeIntervalSince(now()))))
            focusStartedAt = now()
            lastAlarmCheck = .distantPast
            phase = .focused
            startTicker()
        } catch {
            phase = .idle
            errorMessage = "Could not start the focus session. \(error.localizedDescription)"
        }
    }

    /// Ends the running session because the user stopped it. The elapsed time
    /// is frozen and the session earns a yellow tomato from five minutes up
    /// (T-02, T-07).
    func stopByUser() {
        updateRemaining()
        guard let session = activeSession,
              session.status == .running,
              remainingSeconds > 0 else {
            return
        }

        let endedAt = now()
        alarmScheduler.cancelOrStop(id: session.sessionID)
        session.status = .stopped
        session.stopReason = .userStopped
        session.completedDate = endedAt
        session.elapsedSeconds = SessionClock.elapsedSeconds(for: session, endedAt: endedAt)
        save()
        finishFocusScreen()
    }

    /// Reconciles with AlarmKit whenever the app comes back to the foreground.
    func handleScenePhase(_ scenePhase: ScenePhase) async {
        guard scenePhase == .active else { return }
        await reconcile()
    }

    func dismissError() {
        errorMessage = nil
    }

    // MARK: - Countdown

    private func startTicker() {
        tickerTask?.cancel()
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.updateRemaining()
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }

    /// Refreshes `remainingSeconds` from the clock; once the countdown reads
    /// zero and AlarmKit no longer holds the alarm (the alert was dismissed),
    /// completes the session.
    private func updateRemaining() {
        guard let session = activeSession else { return }

        if session.isStopwatch {
            remainingSeconds = max(0, Int(now().timeIntervalSince(session.startDate)))
            return
        }

        guard let endDate = session.endDate else { return }
        remainingSeconds = max(0, Int(ceil(endDate.timeIntervalSince(now()))))

        guard session.status == .running, remainingSeconds == 0 else { return }

        let current = now()
        guard current.timeIntervalSince(lastAlarmCheck) >= 1 else { return }
        lastAlarmCheck = current

        if !alarmScheduler.isScheduled(id: session.sessionID) {
            complete(session)
        }
    }

    // MARK: - AlarmKit updates

    /// AlarmKit reported the alarms it still holds. If the active session's
    /// alarm is gone: complete when `endDate` has passed, otherwise stop the
    /// session (the user ended it from the Live Activity, or the alarm was
    /// cancelled).
    func handleAlarmUpdate(_ alarmIDs: [UUID]) {
        guard let session = activeSession, session.status == .running else { return }

        // The first emission after scheduling can arrive before the new alarm
        // is listed; ignore absences for a couple of seconds after starting.
        if let focusStartedAt, now().timeIntervalSince(focusStartedAt) < 2 {
            return
        }

        if alarmIDs.contains(session.sessionID) {
            return
        }

        guard let endDate = session.endDate else { return }
        if endDate <= now() {
            complete(session)
        } else {
            interrupt(session)
        }
    }

    // MARK: - Restore / reconcile

    /// Reconciles the stored `running` session with AlarmKit on launch.
    ///
    /// - No running session → nothing to restore, orphan alarms are cancelled.
    /// - Alarm still held by AlarmKit and `endDate` ahead → keep running.
    /// - `endDate` passed and alarm still alerting → keep the focus screen up
    ///   until the user stops the alarm; then complete.
    /// - `endDate` passed and alarm gone → complete.
    /// - End requested from the Live Activity → stop (`stopped`/`userStopped`),
    ///   even if the app only launches after `endDate`.
    /// - Alarm gone before `endDate` → stop (`interrupted`), elapsed frozen.
    /// - Extra running sessions → stopped as `interrupted`; a running stopwatch
    ///   is stopped too (its own flow arrives in #9).
    func restoreActiveSession() async {
        guard activeSession == nil else { return }
        guard let modelContext else { return }

        let descriptor = FetchDescriptor<FocusSession>(
            sortBy: [SortDescriptor(\.startDate, order: .reverse)]
        )
        guard let fetched = try? modelContext.fetch(descriptor) else { return }
        let running = fetched.filter { $0.status == .running }

        guard let active = running.first else {
            cancelOrphanAlarms(keeping: nil)
            phase = .idle
            return
        }

        let endedAt = now()
        for extra in running.dropFirst() {
            extra.status = .interrupted
            extra.stopReason = .interrupted
            extra.completedDate = endedAt
            extra.elapsedSeconds = SessionClock.elapsedSeconds(for: extra, endedAt: endedAt)
        }
        save()

        cancelOrphanAlarms(keeping: active.sessionID)

        guard !active.isStopwatch else {
            active.status = .interrupted
            active.stopReason = .interrupted
            active.completedDate = endedAt
            active.elapsedSeconds = SessionClock.elapsedSeconds(for: active, endedAt: endedAt)
            save()
            phase = .idle
            return
        }

        // The user already ended this session from the Live Activity; the app
        // may only be launching now, possibly after the planned end.
        if FocusEndSignal.isPending(for: active.sessionID, in: defaults) {
            interrupt(active)
            return
        }

        activeSession = active
        focusStartedAt = active.startDate
        lastAlarmCheck = .distantPast
        updateRemaining()

        let alarmStillScheduled = alarmScheduler.isScheduled(id: active.sessionID)

        if let endDate = active.endDate, endDate <= now() {
            if alarmStillScheduled {
                // The alarm is still ringing; wait for the user to stop it.
                phase = .focused
                startTicker()
            } else {
                complete(active)
            }
        } else if alarmStillScheduled {
            phase = .focused
            startTicker()
        } else {
            interrupt(active)
        }
    }

    /// Foreground reconciliation: restores the session if the controller is
    /// not showing one yet, otherwise checks the active alarm against AlarmKit.
    func reconcile() async {
        if activeSession == nil {
            await restoreActiveSession()
            return
        }

        guard let session = activeSession, session.status == .running else { return }
        updateRemaining()
        guard session.status == .running else { return }

        guard !alarmScheduler.isScheduled(id: session.sessionID) else { return }

        if let endDate = session.endDate, endDate <= now() {
            complete(session)
        } else {
            interrupt(session)
        }
    }

    private func cancelOrphanAlarms(keeping alarmID: UUID?) {
        for id in alarmScheduler.allAlarmIDs() where id != alarmID {
            alarmScheduler.cancelOrStop(id: id)
        }
    }

    // MARK: - Completion

    private func complete(_ session: FocusSession) {
        if session.status == .running {
            let endedAt = now()
            session.status = .completed
            session.stopReason = .timeUp
            session.completedDate = endedAt
            session.elapsedSeconds = SessionClock.elapsedSeconds(for: session, endedAt: endedAt)
            save()
        }

        finishFocusScreen()

        if !session.tomatoSpawned {
            session.tomatoSpawned = true
            save()
            onSessionCompleted?(session)
        }
    }

    private func interrupt(_ session: FocusSession) {
        guard session.status == .running else { return }

        let now = now()
        if let requestedAt = FocusEndSignal.consume(for: session.sessionID, fallback: now, in: defaults) {
            // End tapped in the Live Activity: the user stopped the session.
            let endedAt = min(now, max(requestedAt, session.startDate))
            session.status = .stopped
            session.stopReason = .userStopped
            session.completedDate = endedAt
            session.elapsedSeconds = SessionClock.elapsedSeconds(for: session, endedAt: endedAt)
        } else {
            // The alarm disappeared without the user ending it.
            session.status = .interrupted
            session.stopReason = .interrupted
            session.completedDate = now
            session.elapsedSeconds = SessionClock.elapsedSeconds(for: session, endedAt: now)
        }
        save()
        finishFocusScreen()
    }

    /// Completed sessions and their planned minutes for the current day, used
    /// for the Live Activity snapshot taken when a session starts.
    private func todayStats() -> (completed: Int, minutes: Int) {
        guard let modelContext else { return (0, 0) }
        guard let sessions = try? modelContext.fetch(FetchDescriptor<FocusSession>()) else {
            return (0, 0)
        }

        let today = now()
        let completedToday = sessions.filter { session in
            guard session.status == .completed, let completedDate = session.completedDate else {
                return false
            }
            return calendar.isDate(completedDate, inSameDayAs: today)
        }

        return (
            completedToday.count,
            completedToday.reduce(0) { $0 + $1.plannedMinutes }
        )
    }

    private func finishFocusScreen() {
        tickerTask?.cancel()
        tickerTask = nil
        activeSession = nil
        remainingSeconds = 0
        focusStartedAt = nil
        phase = .idle
    }

    private func save() {
        try? modelContext?.save()
    }
}
