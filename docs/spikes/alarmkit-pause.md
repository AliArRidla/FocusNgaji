# Spike: AlarmKit pause/resume semantics (M2-1, issue #7)

> **Status: closed — not adopted.** While this spike was being merged, the product decision
> changed: **v1 has no pause**, only start and stop (DECISIONS.md S-06, 28 Dec 2026). Leaving
> a session mid-way ends it as a stop (`interrupted`, treated like `stopped`, T-07). The
> findings below still stand — AlarmKit does support native pause/resume — and are kept as
> reference should pause return. The "Decision", "Engine rules" and device checklist sections
> are historical and are **not** implemented.

**Question (DECISIONS.md O-02):** does AlarmKit support pausing a countdown natively, how do
live activities reflect it, and how should pause behave across app termination?

**Answer:** yes — AlarmKit has first-class pause/resume since iOS 26.0. FocusNgaji does not
use it in v1 (no pause, S-06), but the capability and the would-be rules are recorded here.

- **Examined:** `AlarmKit.swiftinterface` and `ActivityKit.swiftinterface` in
  `iPhoneOS27.3.sdk` (Xcode 27.3), plus Dzikr Tracking's `AlarmScheduler` /
  `FocusSessionController` and `DzikrAlarmLiveActivity`.
- **Target check:** the prototype below typechecks against `arm64-apple-ios27.2-simulator`
  with the project flags (Swift 5, MainActor default isolation, iOS 27.2 target).
- **Not verified on hardware:** AlarmKit countdown and button behaviour cannot be exercised
  in the simulator; the device checklist at the end is the acceptance gate for #8/#9.

## Findings (from the SDK interface)

1. **Pause/resume APIs exist on `AlarmManager`** (iOS 26.0+):
   `pause(id:)`, `resume(id:)` alongside `schedule`, `countdown`, `cancel`, and `stop`.
   `Alarm.State` has four cases: `scheduled`, `countdown`, `paused`, `alerting`.
2. **Presentations support pause natively.**
   `AlarmPresentation.Countdown(title:pauseButton:)` takes an optional `AlarmButton`;
   `AlarmPresentation.Paused(title:resumeButton:)` is the card shown while paused, and
   `AlarmPresentation(alert:countdown:paused:)` wires all three. These buttons are
   system-managed `AlarmButton`s — like Dzikr's deprecated `stopButton`, they need no
   `AppIntent` (unlike the alert's `stopIntent`/`secondaryIntent`). Dzikr left
   `pauseButton` nil and supplied no `paused` presentation, which is why its countdown has no
   pause control.
3. **State is observable.** `manager.alarms` returns `[Alarm]` with `state`, and
   `alarmUpdates` emits `[Alarm]` (not just ids). A pause/resume tapped on the Lock Screen
   or Dynamic Island therefore surfaces as a `.countdown → .paused → .countdown` transition.
4. **Authoritative paused numbers live in the Live Activity state.**
   `AlarmPresentationState.Mode` carries `.countdown(totalCountdownDuration,
   previouslyElapsedDuration, startDate, fireDate)` and `.paused(totalCountdownDuration,
   previouslyElapsedDuration)`, readable from
   `Activity<AlarmAttributes<Metadata>>.activities[].content.state.mode`. `previouslyElapsedDuration`
   maps directly onto `FocusSession.elapsedSeconds`.
5. **There is no update call.** `AlarmManager` has no `update(id:)`; changing a scheduled
   alarm means `cancel` + `schedule` with the same id. That is still how **extend +5 min**
   must work — and how a resume would have worked if native pause were unavailable.
6. **Dzikr has no pause today.** `AlarmScheduler.schedule` builds a countdown with no pause
   presentation and `FocusSessionController` only stops/completes/interrupts; there is no
   existing pause code to port.

## Decision (superseded: pause is not in v1 — S-06)

**Native AlarmKit pause/resume would be the way to build pause** if the product brings it
back (`DECISIONS.md` S-06, O-02). v1 does not pause at all: start/stop only.

| Alternative | Why not |
|-------------|---------|
| Cancel + reschedule remaining time | Throws away the alarm's Live Activity and schedule, re-enters `schedule` (latency, extra `alarmUpdates` churn that the restore logic must ignore), and needs its own remaining-time bookkeeping to survive termination. Only remaining use is extend +5 (no update API). |

Native pause wins because:

- the alarm id never changes, so `isScheduled(id:)` and the completion/interruption
  detection in Dzikr's engine keep working untouched;
- AlarmKit owns the countdown arithmetic across pause/resume (`fireDate` shifts by the
  paused interval, `previouslyElapsedDuration` accumulates), and the paused Live Activity
  shows the frozen state;
- pause/resume work from the app **and** from the system Live Activity controls, with one
  observable state machine.

## Engine rules for #8/#9 (historical — not wired in v1)

These rules were written when pause was in scope and mention the `pausedRemainingSeconds`
field, which was removed from `FocusSession` when pause left v1. Kept for reference only.

Model fields already exist: `elapsedSeconds` (accumulated focused time), `endDate` (planned
end, recomputed on pause/extend), `pausedRemainingSeconds` (set while paused). In addition the
controller keeps a transient `runningSince: Date?` (start of the current uninterrupted run).

- **Pause** (app button or observed `.paused`): `elapsedSeconds += now - runningSince`;
  `pausedRemainingSeconds = max(0, ceil(endDate - now))`; `runningSince = nil`; call
  `manager.pause(id:)` (skip when the transition came from AlarmKit).
  `SessionClock.focusedSeconds(recorded:runningSince:now:)` already returns recorded-only
  while `runningSince == nil`.
- **Resume:** `endDate = now + pausedRemainingSeconds`; `pausedRemainingSeconds = nil`;
  `runningSince = now`; call `manager.resume(id:)`. The alarm keeps its id and resumes its
  own countdown, which matches the recomputed `endDate`.
- **External pause/resume from the Live Activity:** `alarmUpdates` delivers the new
  `Alarm.State`; the controller applies the same bookkeeping at that moment (alarm state is
  the source of truth for *whether* it is paused; the store's `endDate` gives the remaining
  time). If the two ever disagree after termination, restore follows the store's
  `pausedRemainingSeconds` and the alarm's state.
- **Restore on launch:** an existing alarm in state `.paused` restores as **paused**, not
  interrupted — Dzikr's check (`isScheduled(id:)`) only asks whether the alarm exists, so
  the port must inspect `state` first:
  - `.countdown` / `.scheduled` → still running;
  - `.paused` → paused with `pausedRemainingSeconds` from the store (fallback: Live Activity
    `.paused` numbers if the store field is missing);
  - `.alerting` → wait for the user to stop (or complete once the alarm disappears and
    `endDate <= now`);
  - no alarm → `endDate <= now` completes, otherwise `interrupted` (an alarm that vanished
    mid-countdown).
- **Stop while paused:** state is `.paused` (not `.alerting`), so `cancelOrStop` calls
  `cancel(id:)`. Device check: if `cancel` throws from the paused state, fall back to
  `stop(id:)`.
- **Extend +5 while running or paused:** cancel + `schedule(id: same)` with a new
  `countdownDuration` (no update API); while paused also add 300 s to
  `pausedRemainingSeconds` so resume recomputes the right `endDate`.
- **Alarm ringing while paused:** not expected — a paused alarm cannot fire. If AlarmKit
  ever alerts while the store says paused, the alert wins (complete on alert, not on
  `endDate`).
- **Stopwatch:** unaffected — no AlarmKit countdown; pause/resume are purely app-side
  (`elapsedSeconds` + `runningSince`).

## Prototype

Compile-only, kept out of the repo (never shipped):

```swift
import ActivityKit
import AlarmKit
import AppIntents
import Foundation
import SwiftUI

struct SpikeAlarmMetadata: AlarmMetadata {
    var sessionID: UUID
    var plannedMinutes: Int
}

@MainActor
enum AlarmKitPausePrototype {
    static let manager = AlarmManager.shared

    static func scheduleCountdown(alarmID: UUID, sessionID: UUID, minutes: Int, tint: Color) async throws {
        let alert = AlarmPresentation.Alert(title: "Focus complete")
        let countdown = AlarmPresentation.Countdown(
            title: "Focusing",
            pauseButton: AlarmButton(text: "Pause", textColor: .white, systemImageName: "pause.fill")
        )
        let paused = AlarmPresentation.Paused(
            title: "Paused",
            resumeButton: AlarmButton(text: "Resume", textColor: .white, systemImageName: "play.fill")
        )
        let presentation = AlarmPresentation(alert: alert, countdown: countdown, paused: paused)
        let attributes = AlarmAttributes(
            presentation: presentation,
            metadata: SpikeAlarmMetadata(sessionID: sessionID, plannedMinutes: minutes),
            tintColor: tint
        )
        let configuration = AlarmManager.AlarmConfiguration(
            countdownDuration: Alarm.CountdownDuration(preAlert: TimeInterval(minutes * 60), postAlert: nil),
            attributes: attributes
        )
        _ = try await manager.schedule(id: alarmID, configuration: configuration)
    }

    static func pause(id: UUID) throws { try manager.pause(id: id) }
    static func resume(id: UUID) throws { try manager.resume(id: id) }

    static func state(of id: UUID) throws -> Alarm.State? {
        try manager.alarms.first { $0.id == id }?.state
    }

    static func pausedNumbers(alarmID: UUID) -> (total: TimeInterval, elapsed: TimeInterval)? {
        Activity<AlarmAttributes<SpikeAlarmMetadata>>.activities
            .first { $0.attributes.metadata?.sessionID == alarmID }?
            .content.state.mode.pausedNumbers
    }
}

private extension AlarmPresentationState.Mode {
    var pausedNumbers: (total: TimeInterval, elapsed: TimeInterval)? {
        if case .paused(let paused) = self {
            return (paused.totalCountdownDuration, paused.previouslyElapsedDuration)
        }
        return nil
    }
}
```

Checked with:

```sh
xcrun swiftc -typecheck -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  -target arm64-apple-ios27.2-simulator -swift-version 5 -default-isolation MainActor \
  -enable-upcoming-feature MemberImportVisibility -enable-upcoming-feature ApproachableConcurrency \
  AlarmKitPausePrototype.swift
# exit 0, no warnings
```

## Limitations

- No physical-device run in this spike (agent sandbox has no simulator or device); the
  checklist below is run during #8/#9.
- AlarmKit exposes the paused numbers through the Live Activity's content state; if
  `Activity<AlarmAttributes<…>>.activities` does not list an AlarmKit-managed activity on
  device, the engine falls back to the store (`pausedRemainingSeconds`, `endDate`) — the
  store is authoritative either way.
- Changing an alarm (extend) still costs a cancel + schedule; only pause/resume are native.
- The alert presentation on iOS 26.1+ no longer uses `stopButton`; the port keeps Dzikr's
  `stopIntent` approach for the End control and adds pause/resume via the countdown/paused
  presentations.

## Device verification checklist (run in #8/#9)

- [ ] Start a 1-minute countdown; pause in the app → Live Activity shows the paused card,
      no alarm rings at the original end time; resume → alarm fires after the remaining time.
- [ ] Tap Pause and Resume on the Live Activity → the app's remaining time freezes and
      continues in step, and `elapsedSeconds` excludes the paused interval.
- [ ] Kill the app while paused, relaunch → session restores paused with the same remaining
      time; resume works.
- [ ] Kill the app while running, relaunch → session restores running (unchanged from Dzikr).
- [ ] Stop while paused → alarm cancels (or falls back to `stop`), session is `stopped`,
      elapsed time excludes the pause; a ≥ 5-minute session earns a yellow tomato.
- [ ] Extend +5 while running and while paused → alarm fires 5 minutes later, `endDate`
      and `plannedMinutes` updated.
- [ ] Let a paused session sit past its original `endDate` → nothing rings.
- [ ] Pause/resume a stopwatch → purely app-side, no alarm involved.
