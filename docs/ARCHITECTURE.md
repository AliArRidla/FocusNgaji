# Architecture (planned)

This document describes how FocusNgaji is put together. It is written before the code so the
build can proceed in small, reviewable pull requests. See [`DECISIONS.md`](DECISIONS.md) for
the *why* behind each choice.

## 1. Overview

FocusNgaji is a single iOS app plus one widget extension, built entirely on Apple frameworks —
no third-party dependencies.

```mermaid
flowchart LR
    subgraph App["FocusNgaji (iOS app)"]
        H[Home + SpriteKit pile] --> E[Session engine]
        E --> DB[(SwiftData)]
        E --> A[AlarmKit]
        E --> LA[Live Activity]
        P[Duration picker / Focus screen / Break offer] --> E
        K[Calendar · Summary · Settings] --> DB
        BLK[Screen Time shield] --> E
    end
    subgraph Shared["Compiled into app + widget"]
        M[FocusSession / FocusCategory models]
        AM[Alarm metadata]
        INT[App Intents]
    end
    subgraph Widget["FocusNgajiWidgetExtension"]
        W1[Live Activity + Dynamic Island]
        W2[Lock Screen widget]
        W3[Home Screen widget]
    end
    Widget --> INT
    Widget --> M
    A -. broadcasts .-> W1
```

## 2. Targets & source layout

| Target | Responsibility |
|--------|----------------|
| `FocusNgaji` | The app: home scene, timer engine, calendar, summary, settings, onboarding, app blocking. |
| `FocusNgajiWidgetExtension` | Live Activity, Dynamic Island, Lock Screen widget, interactive Home Screen widget. |
| `Shared` (folder compiled into both targets) | Models, alarm metadata, App Intents, tomato rules, date helpers. |

```
FocusNgaji/
├── FocusNgaji/                  App target sources
│   ├── App/                     Entry point, model container, seeding
│   ├── DesignSystem/            Palette, typography, shared components
│   ├── Home/                    SpriteKit scene + home overlays + paged canvas
│   ├── Session/                 Engine, alarm, break, tomato rules
│   ├── Focus/                   Focus screen, duration picker, hold-to-stop
│   ├── Calendar/                Weekly calendar, session detail, manual entry
│   ├── Summary/                 Stats, charts, streak
│   ├── Settings/                Settings, categories, onboarding
│   ├── Blocking/                Screen Time / ManagedSettings
│   └── Resources/               Asset catalog, Localizable strings (en, id)
├── FocusNgajiWidget/            Widget extension sources
├── Shared/                      Code compiled into the app and widget extension
│   ├── Models/                  SwiftData models, enums, default category seeds
│   ├── Rules/                   Pure domain rules (no UIKit/SpriteKit imports)
│   └── Settings/                AppSettings wrapper over UserDefaults
├── FocusNgajiTests/             Swift Testing unit tests
├── Config/                      Info.plist, entitlements
└── docs/
```

## 3. Data model (SwiftData)

### `FocusCategory`

The model is named `FocusCategory` (not `Category`) so the bare name never collides with the
`Category` type the Objective-C runtime exports into every file that imports Foundation.

| Field | Type | Notes |
|-------|------|-------|
| `id` | `UUID` | Stable identity for widgets, intents, and future sync. |
| `name` | `String` | Localizable defaults live in seeding, user renames are stored as-is. |
| `colorHex` | `String` | One of the palette colors or a picker value. |
| `systemImage` | `String` | SF Symbol shown in chips and calendar legend. |
| `focusMinutes` | `Int` | Per-category duration (default 25). |
| `sortOrder` | `Int` | Chip and list order. |
| `isArchived` | `Bool` | Soft delete so historical sessions keep their category. |

Defaults seeded once on first launch: Tilawah, Hafalan, Murajaah, Tafsir.

### `FocusSession`

Adapted from Dzikr Tracking's `FocusSession`, extended for categories, manual entries, and
elapsed time.

| Field | Type | Notes |
|-------|------|-------|
| `sessionID` | `UUID` | Also used as the AlarmKit alarm id. |
| `categoryID` | `UUID` | Reference to `FocusCategory.id`. |
| `startDate` | `Date` | |
| `endDate` | `Date?` | Planned end, recomputed on extend. |
| `plannedMinutes` | `Int` | 0 for stopwatch. |
| `isStopwatch` | `Bool` | |
| `isManual` | `Bool` | Manual entries are created already completed. |
| `statusRaw` | `String` | `running`, `completed`, `stopped`, `interrupted`. |
| `stopReasonRaw` | `String?` | `timeUp`, `userStopped`, `interrupted`. |
| `completedDate` | `Date?` | When the session ended or was logged. |
| `elapsedSeconds` | `Int` | Actual focused time; drives the bad-tomato threshold and statistics. |
| `tomatoSpawned` | `Bool` | Prevents double-spawning. |

Tomatoes are **derived**, not stored as objects: `TomatoRules` maps a session to
`.good` (smiling `tomato` artwork, any completed session), `.bad` (sad `tomato-failed-2`
artwork, stopped/interrupted from five minutes up), or `.none`. The category never changes a
tomato's artwork or kind. `StatsSummary` keeps overall `goodTomatoes`/`badTomatoes` totals and,
for the Focus Distribution rows, per-category `goodByCategory`/`badByCategory`/
`sessionsByCategory` counts (T-01, T-02). `TomatoPileProvider`
selects the sessions visible for the chosen range (today / week / month) and carries each
tomato's kind and radius. Both images live in `FocusNgaji/Resources/Assets.xcassets` (app
target; `TomatoArt` maps outcomes to asset names).

### Settings

User preferences live in `UserDefaults` via a typed `AppSettings` wrapper (injectable
`UserDefaults`, keys prefixed `focusngaji.`). Defaults: focus 25 min, short break 5 min, long
break 20 min, long-break interval 4 cycles, `pileRange` `.today`, no selected category,
onboarding not completed. Missing, wrong-type, or unknown raw values fall back to the default
instead of crashing.

`SettingsPage` reads and writes those same keys with `@AppStorage` (identical `focusngaji.`
names), so a change made on Settings reaches Home live: the pile range is read by `HomeView`
through `@AppStorage`, and the Focus Duration row edits the selected category's
`FocusCategory.focusMinutes` — the field the Home ruler writes (H-04). Out-of-range stored
numbers (e.g. an imported 999-minute focus duration) are clamped to the nearest wheel option
by `SettingsFormatting.nearest` for display and selection, and are only rewritten when the
user actually picks a value. `AppSettings.focusMinutes` stays the documented fallback default
and is not written by the Focus Duration row.

`DefaultCategories.seedIfNeeded(in:settings:)` inserts Tilawah, Hafalan, Murajaah, and Tafsir
(V-03 colours; SF Symbols `book`, `brain.head.profile`, `arrow.triangle.2.circlepath`,
`lightbulb`; `sortOrder` 0–3; 25 min) on first launch and sets `didSeedCategories`. The flag,
not the row count, makes seeding idempotent: deleting every category later does not bring the
seeds back, and a store that already holds categories while the flag was lost is left
untouched with the flag restored. `FocusNgajiApp.init` calls it right after creating the
`ModelContainer`.

### Break state

Breaks are **not** `FocusSession`s and never appear in statistics, history, or the tomato
pile. `BreakPlanner` holds transient state (remaining seconds, whether a long break is due)
and schedules its own AlarmKit countdown + Live Activity while running.

## 4. Domain rules

All rules live in `Shared/Rules/` as plain Swift enums (and the one stateful `struct`,
`BreakPlanner`). They import nothing beyond Foundation/CoreGraphics, so the same code runs in
the app, the widget extension, and the unit tests — and every rule is testable without a
store, a view, or a clock (they take `Date` and `Calendar` as parameters).

| Rule | Owner | Tests |
|------|-------|-------|
| Which tomato a session earns (good / bad / none, never split by category) | `TomatoRules` | Yes |
| Tomato size from planned minutes (Dzikr curve) | `TomatoSize` | Yes |
| Which finished sessions appear in the Home pile for today / week / month, with kind (good/bad) and radius | `TomatoPileProvider` | Yes |
| Whether the next break is short or long | `BreakPlanner` (count of completed sessions since the last long break) | Yes |
| Effective focused time of a session (recorded + time since the current run began; elapsed at end capped at the planned length) | `SessionClock` | Yes |
| Aggregations: minutes per category per period, good/bad tomato totals and per-category counts, session counts, all-time summary | `StatsCalculator` | Yes |
| Summary snapshot: totals, previous-period deltas, category rows with largest-remainder shares and per-category tomato counts, 7-day/daily averages, chart buckets/points (hourly day buckets, 23/24/25 on DST days), counted-session list, 14-day activity, global gentle streak, forward navigation | `SummaryCalculator` (Shared/Rules) | Yes |
| Summary copy and text formatting: reference labels and tile titles, period subtitles, detail subtitles, metric segments, compact durations, axis scale/ticks, 12-hour hour labels, bucket titles, deltas, streak copy, row accessibility labels, empty states | `SummaryFormatting` (app target, Foundation-only) | Yes |
| Weekly timeline blocks for the calendar | `TimelineBuilder` | Yes |
| Calendar week: seven day columns, day-clipped blocks, week sessions, week navigation and localized title | `WeekTimeline` | Yes |
| Overlap lanes and day fractions for one timeline column | `DayBlockLayout` (app target) | Yes |
| Streak: consecutive days with ≥ 1 completed session or manual entry | `StreakCalculator` | Yes |
| Manual entries count as completed sessions; form validation (category required, 1–600 min, start not in the future) | `ManualEntryFactory` | Yes |

## 5. Session engine

`FocusSessionController` (adapted from Dzikr Tracking) is the single source of truth for the
running session (`FocusNgaji/Session/FocusSessionController.swift`). It is `@Observable` and
`@MainActor`. AlarmKit sits behind the `AlarmScheduling` protocol (`AlarmScheduler` is the
real implementation), and the clock, calendar, and `UserDefaults` are injectable, so every
state transition is unit-testable (`FocusSessionControllerTests`).

- **Start** — request AlarmKit authorization if needed, schedule the countdown with a
  `FocusAlarmMetadata` snapshot (session id, category id/name/colour, planned minutes,
  today's completed count and minutes) and the category colour as the alarm tint, insert a
  `running` `FocusSession`, and show the focus screen. A countdown always has a planned
  length; stopwatch (`minutes == 0`) is rejected with a message until #9.
- **No pause (S-06)** — sessions only start and stop. The focus screen and Live Activity
  expose no pause control and the AlarmKit countdown keeps `pauseButton` nil. Leaving a
  session mid-way — alarm cancelled, End tapped in the Live Activity, or the alarm missing on
  relaunch before `endDate` — ends it immediately as a stop: `interrupted`, or `stopped` /
  `userStopped` when the user ended it, treated exactly like `stopped` for tomatoes and
  statistics (T-07: bad tomato from 5 minutes up, never good). `elapsedSeconds` is frozen at the
  moment the session ends via `SessionClock.elapsedSeconds(for:endedAt:)`: time since
  `startDate`, capped at the planned length.
- **End from the Live Activity** — `EndFocusIntent` cancels (or stops, when already alerting)
  the alarm and records the session id plus the tap time through `FocusEndSignal` in
  `UserDefaults`. When the engine sees the alarm gone — alarm update, foreground reconcile, or
  restore, even after `endDate` — it consumes the signal and closes the session as
  `stopped` / `userStopped`, with elapsed time up to the tap.
- **Extend (+5 min)** — cancel + reschedule the alarm (AlarmKit has no update call) with
  `remaining + 5 minutes` and update `endDate` / `plannedMinutes`.
- **Complete** — AlarmKit alarm fires or the app reconciles on foreground: mark `completed`
  / `timeUp`, award the tomato once (`tomatoSpawned`, `onSessionCompleted`), then offer a
  break. While the alarm is still ringing past `endDate`, the focus screen waits for the
  user to stop it; AlarmKit dropping the alarm then completes the session.
- **Stop** — hold-to-stop (countdown) or stop button (stopwatch): mark `stopped` /
  `userStopped`, record elapsed time, compute the bad-tomato outcome.
- **Restore** — on launch (`restoreActiveSession()`, from the root view's `.task`) reconcile
  the stored `running` session with AlarmKit (same strategy as Dzikr Tracking): alarm
  `.countdown`/`.scheduled` → keep running; `.alerting` → keep the focus screen up until the
  user stops the alarm, then complete; alarm gone → `completed` if `endDate <= now`,
  otherwise `interrupted` (a stop, T-07). A pending Live Activity end signal wins over the
  `endDate` check. Extra running sessions are closed as `interrupted` and orphan alarms are
  cancelled. `reconcile()` repeats the check whenever the app becomes active.

## 6. Home & navigation

- **`TomatoScene` (SpriteKit, `Home/TomatoScene.swift`)** — port of Dzikr's `GameScene`:
  transparent full-screen scene over the Home gradient, edge loop, dynamic tomatoes,
  accelerometer-driven gravity (60 Hz, 5× tilt), Dzikr's soft impact haptics, and drag/throw
  gestures (drag pauses the body, release applies its velocity). `TomatoNode` draws each
  tomato from the asset catalog — the smiling `tomato` for a good tomato (any completed
  session) or the sad `tomato-failed-2` for a bad tomato (stopped/interrupted from five
  minutes up, T-02) — as an `SKSpriteNode` texture sized `2 × radius / physicsScale` so the
  artwork matches the physics circle; the category never changes the artwork (T-01, T-02).
  `reload(with:)` diffs `TomatoPileProvider` items by session id: a newly finished session
  spawns once near the top **inside** the edge loop (a single tomato at the centre ±30 pt like
  Dzikr's `spawnItem`, a rebuilt batch spread across the width), removed sessions are dropped,
  and existing nodes are not disturbed unless their outcome or radius changed. `TomatoSpawnLayout` is the pure helper that keeps
  every spawned circle fully inside the scene frame — spawning above the frame would land the
  tomato on the invisible outside of the closed edge loop (#46). **The Start button is a
  solid obstacle** (H-03): the scene keeps a static capsule physics body — one middle
  rectangle plus two end circles, the same construction as Dzikr's in-scene Start Focus node —
  at `HomeLayout.startButtonCenter(in:)` (25% from the bottom) with the button size that
  `HomeView` reports through `onGeometryChange`; tomatoes collide and contact-test against
  it, so they bounce off the button and pile on top instead of falling through it.
  `setActive(_:)` pauses the scene and stops accelerometer updates whenever Home is hidden
  (duration/category picker, preparing, focus screen, another pager page) or the app leaves
  the foreground.
- **`HomeView` overlays (SwiftUI)** — the large rounded duration in `Palette.timer` (92 pt,
  centred around 34% of the screen height; tap → `DurationPickerView`), the single category
  selector underneath (a solid `pill` capsule with colour dot + `ink` name + chevron; tap →
  `CategoryPickerView` with horizontally scrollable `CategoryChip`s), and
  `PrimaryCapsuleButton("Start Focus")` — a solid `Palette.button` capsule — at 25% from the
  bottom above the pile (H-03). The selected category's `focusMinutes`
  drives the label; a picker change is stored back on that category (H-04). No navigation
  hints on Home (H-05). `HomePlaceholderView` is retired.
- **`DurationPickerView`** — full-screen flat-`canvas` overlay ported from Dzikr's ruler:
  0 (stopwatch) and 5…180 in 5-minute steps, snapping, per-minute selection haptics, a
  `TomatoGlyph(outcome: .good, …)` preview sized by `TomatoSize` (the smiling artwork for
  every category — the category tint parameter was removed with T-01), a stopwatch
  explanation at 0 ("Earns a bad tomato from 5 minutes."), and a solid Done button at the same
  25% position as Start. VoiceOver exposes it as an adjustable control.
- **`CategoryPickerView`** — full-screen flat-`canvas` overlay with a solid `pill` close button;
  selecting a chip persists `AppSettings.selectedCategoryID` and closes the picker.
- **`PagerCanvas`** (`Home/PagerCanvas.swift`, `Home/PagerLayout.swift`, #16) — the
  four-page canvas. `PagerPage` names the pages and `PagerLayout` holds the pure geometry:
  tile and resting translations, edge clamping, the flip threshold
  `min(max(20% of the axis, 60 pt), 220 pt)`, the axis lock, and `backdropBlend`. Directions
  follow H-05 literally with the content following the finger: Home is at the centre;
  swiping **right** reveals settings (whose tile sits to the left of Home),
  swiping **up** reveals the summary (tile below Home), and swiping **left** reveals
  the weekly calendar (tile to the right of Home). Calendar and Settings swapped sides
  on Dec 30, 2026 at the owner's request (settings left, calendar right). Dragging down
  on Home does nothing (no page below).
  Non-home pages only move back along their own axis and return Home with a swipe in the
  opposite direction (H-06). **Drags are locked to one axis**: after an 8 pt dead zone,
  `PagerLayout.dragAxis(for:)` latches whichever axis moved more and
  `PagerLayout.lockedTranslation(from:drag:axis:page:screenSize:)` keeps only that axis for
  the rest of the gesture. Home therefore never slides diagonally like a free canvas, and a
  mostly vertical scroll on Calendar, Summary, or Settings never nudges those pages
  sideways. `PagerCanvasController` (`@Observable`, `@MainActor`) owns the page, drag
  translation, latched axis (`dragAxis`), and settle animation — a spring (`response 0.42`,
  `dampingFraction 0.9`), replaced by a short ease-out with Reduce Motion. Behind the four
  slabs sits **one shared backdrop**: the Home gradient and the flat `canvas` cross-fade by
  `PagerLayout.backdropBlend(translation:screenSize:)` (0 at Home, 1 on any other page,
  following the axis that travelled furthest), and the pages themselves draw no opaque
  background inside the pager (`pagerDrawsBackdrop` tells `PagerPageScaffold`, `CalendarPage`,
  and `SummaryPage` to skip their own; `HomeView.homeCanvas` has no gradient of its own). At
  rest each page shows exactly its V-08 background; during a swipe the pages slide over one
  continuous surface with no hard colour seam. **Stable page contents:** `PagerCanvas` builds
  each page once when it is created and stores it in a `PagerSlab`; the canvas body reads no
  observable controller state, and only the small `PagerBackdrop` and `PagerSlab` wrappers
  observe `translation`/`page`. Drag and settle frames therefore re-evaluate offsets and hit
  testing without rebuilding Home, Calendar, Summary, or Settings, which keeps swipes smooth
  and pages immediately solid once they settle. `DayTimelineView` also builds each distinct
  week once per body pass instead of once per visible column, so week mode is one
  `WeekTimeline.week` call rather than seven.
- **Gesture ownership** — Home has no SwiftUI drag gesture: `TomatoScene` keeps touches on
  tomatoes for drag/throw, and touches on empty space become a canvas pan reported through
  `onCanvasPanChanged/Ended/Cancelled` (measured in window coordinates so the moving slab
  does not cancel the gesture); the controller latches the pan to one axis. Non-home slabs
  attach a simultaneous `DragGesture` in `.global` coordinates, so scrolling on those pages
  keeps working; the same axis latch means a vertical scroll on Calendar never drags it
  sideways, and a horizontal drag only moves it back towards Home. Only the current page
  accepts touches and VoiceOver focus; every slab is clipped to the full-screen canvas,
  which ignores the safe area. A window probe passes the real safe-area insets to pages
  through `pagerSafeAreaInsets`. `PagerCanvas` exposes "Open Calendar / Summary / Settings"
  VoiceOver actions on the container.
- **`PagerPageScaffold`** (`Home/PagerPageScaffold.swift`) — shared layout for the
  scaffold-based pages (currently Settings, plus preview stand-ins): flat `canvas` background
  (V-08) when used outside the pager; inside `PagerCanvas` the pager's shared backdrop shows
  through (`pagerDrawsBackdrop`). It carries a solid `pill` `CircleIconButton` back arrow
  ("Back to Home", H-06), an optional trailing `accessory` on the back-arrow row, the
  `Typography.screenTitle` title with a `Typography.bodyEmphasis` `inkSoft` supporting line
  (the Settings quote), and a scrolling content column with safe-area padding. `SettingsPage`
  is its only production user since #20 (`Welcome ^_^` header and quote). Summary and
  Calendar own their pinned headers (`pinnedHeader`) and scroll directly. The Home scene is
  paused while any non-home page is showing (`setActive(false)`).
- **Summary** (`SummaryPage`, `SummaryComponents`, `SummaryFocusChart`, `SummaryDetailView` +
  `SummaryTotalsDetailView` / `SummaryPomodoroDetailView` / `SummaryDistributionDetailView` /
  `SummaryHoursDetailView` / `SummaryStreakDetailView`, `SummaryDetailComponents`,
  `SummaryFormatting`, `SummaryPreviewData` (DEBUG), `Shared/Rules/SummaryCalculator.swift`;
  #19, T-04, restyled Jan 2, 2027 to the owner's references 1:1) — revealed by swiping up
  from Home (H-05) and painted on flat `canvas` (outside the pager) or the pager's shared
  backdrop. The pinned header row (`pinnedHeader`) carries only the back circle
  (`CircleIconButton`, "chevron.up", "Back to Home", H-06, solid `pill` fill), the period pill
  (`Day` / `Week` / `Month` / `Year`, menu with a Today / This week / This month / This year
  jump) and the category filter pill (`All Tags`; lists every category plus Clear filter). The
  `Summary` title (`Typography.screenTitle`, no `BETA` pill), the date line (`Dec 29, Today`;
  week range, month, year) and small round `<` `>` step buttons scroll with the content;
  forward is disabled once the current period is reached and `anchorDate` normalises to the
  period start. `SummaryCalculator.snapshot` builds everything in one pure pass on an injected
  `now` and `calendar`: totals, previous period, category rows (seconds desc → sortOrder →
  name → id; largest-remainder whole percentages summing to 100; each row carries that
  category's good/bad tomato counts and session count; fallback "Uncategorised" row and
  `#EE7D2B` colour), chart buckets/points, averages (7-day window ending on the anchor day for
  Day with the previous 7 days as baseline; period focus ÷ days for Week/Month/Year), global
  gentle streak, and forward navigation. The category filter restricts totals, rows, chart,
  sessions, and averages; the streak always counts every category. Cards are
  `SummaryCardButton`s (solid white `Palette.surface`, 28 pt corners, subtle press scale) that
  open a `.fullScreenCover(item:)` through `SummaryDetailRoute`:
  - **Totals** — `SummaryTotalsMetrics`: "Total Pomodoros" (completed sessions, i.e. good
    tomatoes — the reference label) beside "Total Focus" (all counted focused time, including
    sessions that earned no tomato, T-03).
  - **Pomodoro Details** — `SummaryPomodoroMetrics`: "Today's Pomos" (period good tomatoes)
    beside "Abandoned" (bad tomatoes), each with a count delta badge against the previous
    period, over `SummaryTomatoPile`, a decorative good/bad pile clipped by the card's bottom
    corners. Only two tomato kinds, never tinted by category (T-01, T-02).
  - **Focus Distribution** — `SummaryMetricsHeader` ("Today's Focus" beside "7-Day Avg" /
    "Daily Avg", percentage deltas) and one `SummaryCategoryRow` per category: rounded
    category-colour bar sized `min(max(0.52·w, max(50, w·share)), w)` with the whole percent in
    white, bold name, compact duration and good/bad counts (reference shape `3h 17m · 15 1`,
    zero counts omitted). White percentage text is the summary-only V-05 exception.
  - **Focus Hours** — the same metric header, `SummaryFocusChart` (stacked `BarMark`s in
    category colours, `width: .ratio(0.5)`, 2 pt corners, y-axis on the right with "nice" ticks
    from `axisScale`, dotted grid lines, empty buckets as tiny `PointMark` dots, hidden legend,
    height 190) and a full-width `Show All` `PillButton` that opens the Focus Hours detail. Day
    buckets are real local hours (24; 23/25 on DST days) labelled `12AM` / `6AM` / `12PM` /
    `6PM` (`hourTickLabel`; the reference's `12AM`→`12PM` tick typo is corrected); Week = 7
    days labelled `M T W T F S S`, Month = every day with labels every fifth day, Year = 12
    months labelled by initial. Empty periods show `SummaryEmptyState` instead of the chart
    and rows.
  - **Gentle Streak** — kept from #19 although not in the references: flame icon in a `pill`
    circle, current streak value/unit and non-punitive `streakMessage`.

  The detail scaffold (`SummaryDetailView`) reads the same inputs (`route`, `period`,
  `anchorDate`, `filterCategoryID`) and recomputes `SummaryCalculator.snapshot`, so a detail
  page always matches its card; it paints flat `canvas`, pins only a `chevron.left` "Back to
  Summary" circle, and scrolls the route title plus `SummaryFormatting.detailSubtitle` (date
  line, then ` · Category` when a filter is active). `SummaryTotalsDetailView`: period metrics,
  "Compared with the previous day/week/month/year" rows (Pomodoros, Abandoned, Focus time)
  with deltas from `SummaryComparisonRow`, and "All Time" totals from
  `StatsCalculator.allTimeSummary(in:)` (Pomodoros, Abandoned, Focus time, Sessions).
  `SummaryPomodoroDetailView`: metrics + pile, then every counted session in the period from
  `SummaryCalculator.sessions(in:period:containing:filterCategoryID:)`, newest first, with
  tomato artwork, category, date, time range, compact duration and status; tapping a row opens
  the existing `SessionDetailView` sheet through `WeekSession(session:)`
  (`SummaryDetailComponents.swift`, same end/focused-time rules as `TimelineBuilder`).
  `SummaryDistributionDetailView`: metrics + full-width `SummaryCategoryRow`s.
  `SummaryHoursDetailView`: metrics + 260 pt chart + "Breakdown" rows for every bucket with
  focus (`SummaryFormatting.bucketTitle`: local time range for a day, `Mon, Dec 28` for a
  week, `Dec 5` for a month, `December 2026` for a year). `SummaryStreakDetailView`: hero
  card, `streakExplanation`, and a "Last 14 Days" grid from
  `SummaryCalculator.recentActivity(sessions:endingOn:days:)` (today ring, tomato-filled
  completed days, `pill` rest days, legend, per-day VoiceOver labels). `SummaryFormatting`
  holds all copy/formatting as Foundation-only helpers with fixed-calendar unit tests;
  `bucketTitle` normalises the narrow no-break space (U+202F) newer ICU versions put before
  AM/PM to a plain space. `SummaryPreviewData.container()` (DEBUG only) seeds an in-memory
  store for previews. Labels match the references (`Total Pomodoros`, `Total Focus`,
  `Abandoned`, `All Tags`, `Show All`); the reference `BETA` pill and `FocusPomo PLUS / Try
  Free` paywall banner are intentionally omitted.
- **Settings** (`SettingsPage`, `SettingsFormatting`, `SettingsComponents`, `CategoriesView`,
  `CategoryEditorView`; #20, H-02, H-07, restyled Jan 2, 2027 to the owner's FocusPomo
  Settings references — tablet screenshots plus the phone top — in a hybrid scope chosen by
  the owner) — revealed by swiping right from Home (H-05) and laid out with
  `PagerPageScaffold`: `Welcome ^_^` title, the reference quote as subtitle, and grouped
  sections (`SettingsSection` = muted bold header aligned with the row titles + `SettingsCard`,
  a `CardPanel(style: .grouped)` with 20 pt inner horizontal inset and no dividers; rows are
  `SettingsLinkRow`/`SettingsRow` with title, supporting line, muted `SettingsValueLabel`, and
  chevron). Sections in order: **Pomodoro Technique** (`Focus Duration` editing the selected
  category's `focusMinutes` with the category named in the subtitle and disabled when no
  active category exists; `Pomodoro Cycle` `4`; `Short Break` `5min`; `Long Break` `20min`;
  the reference descriptions kept verbatim); **Categories** (`Manage Categories`, value =
  active count, opens `CategoriesView` in a `fullScreenCover`); **Tomatoes Setting**
  (`Display Tomatoes`, value = `Today` / `This week` / `This month`, H-02); **App Blocker**
  (non-interactive row, `Coming soon`, placeholder for M4-3 #24); **About** (app name,
  tagline, `Version` read from the bundle, e.g. `1.0 (1)`). The reference paywall banner,
  `PLUS`/`NEW` badges, and rows without a FocusNgaji feature (Get Support, Notifications,
  Sync, Date & Time, Language, Apple Health, Support Us) are intentionally omitted. Every
  duration/cycle/range row opens `SettingsOptionSheet` — a 420 pt sheet with a wheel
  `Picker` and a solid primary `Done` button — live-bound to `@AppStorage` or the category
  model so the row behind it updates while scrolling. `SettingsFormatting` (Foundation-only)
  owns the reference copy, option lists (focus 5–180 step 5 with `0` kept as `Stopwatch`,
  short break 1–30, long break 5–60 step 5, cycle 1–12), labels (`25min`, `4`, `Today`),
  nearest-option clamping, version formatting, category-name validation (trimmed, non-empty,
  ≤24 characters, unique case-insensitively), and `nextSortOrder`.
  - `CategoriesView` lists active categories (colour dot, name, duration, chevron), an
    Archived section with a note that archived categories stay out of Home/new entries while
    their sessions remain in calendar and summary, empty states, and an expanding tonal
    `Add Category` pill. Rows and the pill open `CategoryEditorView` in a
    `fullScreenCover(item:)`.
  - `CategoryEditorView` edits local state until Save: name field (solid `surface` field with
    inline `SettingsInlineError`, matching `ManualEntryView`), colour (four ringed V-03
    preset swatches plus a `ColorPicker` that stores an opaque `#RRGGBB` via
    `HexColor(uiColor:)`), and the per-category Focus Duration wheel. Saving a new category
    appends it at `nextSortOrder`; editing writes name, colour, and normalised duration
    (stopwatch `0` preserved). Existing categories can be archived/unarchived, and deleted
    behind a confirmation dialog that explains sessions remain as "Uncategorised" — only the
    category row is removed, sessions keep their `categoryID`, and the Home selection is
    cleared when it pointed at the deleted category. Home and Settings fall back to the first
    active category, so archiving or deleting the last active category leaves Start disabled
    until a category is added. Break and cycle values persist to `AppSettings` for the break
    flow (#10), which is not wired yet.
- **Weekly calendar** (`CalendarPage`, `DayTimelineView`, `DayBlockLayout`,
  `SessionDetailView`, `ManualEntryView`, `CalendarFormatting`; #17, #18, T-05, T-06) —
  `WeekTimeline` builds the week containing a date with the locale's week start: seven
  `CalendarDay` columns with blocks clipped to each day (a session crossing midnight fills
  the end of one column and the start of the next) plus `WeekSession`s once, carrying status,
  tomato outcome, planned minutes, and the manual flag. Running sessions stay out
  (`TimelineBuilder`). `CalendarPage` opens on today with a pinned header (`pinnedHeader`,
  solid `pill` controls): a back arrow (`CircleIconButton`, "Back to Home", H-06), the
  localized day title ("Dec 29, Today"), a mode menu (1 day / 2 days / Week, Previous week,
  Next week, Today — stored in `calendar.visibleDayCount`, default 2 days), and a "+"
  button. Below it sits a week strip of seven day pills; the selected day is white on a
  `tomato` fill, and in 2-day mode it is joined to the previous day with a pinched
  `JoinedDaysShape` pill. The header scrolls content underneath with a soft top edge effect;
  the page paints flat `canvas` only outside the pager. `DayTimelineView` is a scrolling
  24-hour timeline (120 pt per hour, dashed hour grid in the gutter) with one column for 1
  day, two for 2-day mode, or seven for week mode. Short blocks reserve at least the drawn
  minimum height in their lane via `DayBlockLayout.layout(minimumDuration:)` (lane assignment
  stays deterministic; overlaps split into equal lanes). Blocks are category-tinted **solid**
  rounded cards with the category name in white and the compact duration in dark text; week
  mode draws slim colour bars only (V-09 revised — see DECISIONS.md). The timeline scrolls to
  the first session hour on appear and whenever the visible dates change, else the current
  hour. Tapping a block presents `SessionDetailView` (category, full date, time range,
  focused and planned durations, status, source, good/bad tomato artwork via `TomatoDot` and
  `CalendarFormatting.tomatoLabel` — "Good tomato" / "Bad tomato" / "No tomato") in a sheet.
  The "+" button presents `ManualEntryView`: category chips, date and start-time pickers,
  solid `pill` duration field, inline validation messages after a save attempt, and a
  full-width solid Save button. On save the form calls `ManualEntryFactory.makeSession`
  (status `.completed`, `isManual = true`, good tomato), inserts it into SwiftData, moves the
  calendar to the entry's day, and dismisses; `@Query` in `CalendarPage` and `HomeView`
  refreshes the calendar, statistics, streak, and pile immediately.

## 7. Design system

- Semantic color tokens for light and dark (`Palette.canvas`, `.panel`, `.surface`,
  `.groupFill`, `.pill`, `.ink`, `.inkSoft`, `.timer`, `.tomato`, `.deltaUp`, `.button`,
  `.onButton`, `.buttonSheen`, `.buttonShade`, `.line`, gradients) locked to `DECISIONS.md`
  (V-01, V-04, V-06) by `DesignSystemTests`.
- **Solid surfaces** (`DesignSystem/SolidSurfaces.swift`, V-08, V-10 revised Jan 2, 2027):
  Liquid Glass fills were retired after the owner's summary references. `solidFill(in:fill:)`
  fills a shape with a semantic colour and `pinnedHeader` pins a header with the system
  scroll-edge blur (`scrollEdgeEffectStyle(.soft, for: .top)` + `safeAreaBar(edge: .top)` on
  iOS 26+, `safeAreaInset` + `.ultraThinMaterial` otherwise). `CardPanel` is a solid card —
  `Palette.surface` (white in light) for `.panel`, `Palette.groupFill` for `.grouped` — with
  28 pt continuous corners and no outline. `PrimaryCapsuleButton` is a solid `Palette.button`
  capsule with a `Palette.onButton` label; `PillButton` is solid `pill` (tonal) or `surface`
  with a hairline ring (outline), and `expands: true` stretches it full width (Show All);
  `CircleIconButton` is a 44 pt `pill` circle; `CategoryChip` is a solid `surface` capsule
  with a colour dot and selection ring; `SegmentedPill` is a `pill` capsule with a `surface`
  selected segment. The Home category selector, Focus category badge, manual-entry duration
  field, and calendar controls use the same `solidFill` treatment. Pinned headers are used by
  Calendar, by `PagerPageScaffold` pages (Settings), and by Summary and its detail pages.
- Backgrounds: gradient Home, flat `canvas` on every other page (`ScreenBackground(style:)`,
  V-08). Inside `PagerCanvas` one shared backdrop draws both and cross-fades between them
  while pages move, so at rest the rule holds and during swipes the surface stays continuous.
- Typography helpers: SF Pro Rounded everywhere; 92 pt bold rounded timer, `.metric` /
  `.metricUnit` for summary numbers, `.metricLabel` / `.metricDelta` for summary captions and
  delta badges, tabular digits for changing numerals (V-07).
- Shared components: `PrimaryCapsuleButton`, `PillButton`, `CircleIconButton`,
  `CategoryChip`, `SegmentedPill`, `MetricTile` (segmented value: large numerals with small
  unit suffixes, plus a `value:unit:` convenience), `SectionHeader` (title and optional
  subtitle), `CardPanel`, `SettingsRow`, `TomatoGlyph` (asset-backed good/bad tomato at any
  diameter). Settings building blocks live in `Settings/SettingsComponents.swift`:
  `SettingsSection` / `SettingsCard`, `SettingsLinkRow` with `SettingsRowButtonStyle` (solid
  `pill` press highlight, disabled dim), `SettingsValueLabel`, `SettingsInlineError`, and
  `SettingsOptionSheet`.
- Tomato artwork (`DesignSystem/Components/TomatoGlyph.swift`, `TomatoArt`): only two kinds —
  good = smiling `tomato`, bad = sad `tomato-failed-2`, both from the app asset catalog; used
  by the summary Totals and Pomodoro Details metrics, the decorative pile, the Pomodoro
  Details session list, `TomatoDot`, `DurationPickerView`, and `TomatoNode` via
  `SKTexture(imageNamed:)`. Focus Distribution rows show per-category good/bad counts as
  numbers beside this artwork. Never tinted by category (T-01, T-02).
- Focus screen (`FocusView`, `Focus/`): flat `canvas` background, a solid `pill` category pill
  (colour dot + `ink` label, V-05), the 92 pt rounded monospaced timer in `.timer`, and the
  stop control at the bottom: `HoldToStopControl` for countdowns (1.8 s hold, category-tinted
  progress bar, ramping haptics, VoiceOver action), a plain solid Stop pill for stopwatches
  (S-08), and a "Time's up" notice while a finished alarm is still ringing. No back button,
  pause control, or music/audio icon (S-06, S-10).
- Home and its pickers (`HomeView`, `Home/`): gradient background, `Palette.timer` numerals,
  category selector as a solid `pill` capsule in `ink` with a category-colour dot, a solid
  `Palette.button` Start capsule, and asset-backed good/bad tomatoes (smiling `tomato` / sad
  `tomato-failed-2`, never tinted by category); the duration ruler keeps its selected numeral
  in `ink` (category colours never carry text, V-05) with a `tomato` centre marker, previews
  the good tomato artwork, and both pickers sit on flat `canvas` (V-08) with solid
  `pill`/`surface` controls.
- Summary (`SummaryPage`, `Summary/`): pinned header row with a solid `pill` circle, period
  pill, and filter pill; scrolling title and date; solid white `surface` cards
  (`SummaryCardButton`, `CardPanel`) with summary metrics in `Palette.ink`/`inkSoft` (V-07);
  category-colour stacked chart bars; `SummaryCategoryRow` bars with a category-colour fill
  and white whole-percent text (the summary-only V-05 exception; name, duration and tomato
  counts stay in `ink`/`inkSoft` on the white card, and VoiceOver repeats the share, duration,
  and counts). Deltas use `Palette.deltaUp` for rises and "New", `Palette.inkSoft` for
  decreases and "No change". Tomato metrics and the decorative pile use the good/bad
  artwork, never category colours. Detail pages reuse the same solid cards and draw flat
  `canvas` under a pinned `chevron.left` header.
- Settings (`SettingsPage`, `CategoriesView`, `CategoryEditorView`, `Settings/`): `Welcome ^_^`
  title and quote, muted `cardTitle` section headers in `inkSoft`, grouped `groupFill` cards
  with `ink` row titles, `inkSoft` descriptions and values, `inkSoft` chevrons, and no
  dividers. Controls stay solid: `pill` back circle, `pill` pressed-row highlight, `surface`
  name field with a `line`/`tomato` border, expanding tonal/outline `PillButton`s and a solid
  `button` capsule Save. Category colours appear only as dots and swatch fills, never behind
  text (V-05), and the swatch selection ring uses `ink`. `SettingsOptionSheet` sits on flat
  `canvas` with a solid primary `Done` button. `CategoriesView` and `CategoryEditorView` are
  `fullScreenCover` pages with the same pinned `chevron.left` header as the summary details
  ("Back to Settings" / "Back to Categories").
- Weekly calendar (`CalendarPage`, `DayTimelineView`, `Calendar/`): scrolling content under a
  pinned header, solid `pill` day pills with a `tomato`-filled joined pill for the 2-day
  range, and category-tinted solid timeline blocks with white category names and dark
  durations (V-09 revised). Chips, pickers, and detail rows keep `ink` text on solid neutral
  surfaces; validation icons stay `tomato`, validation copy stays `ink`. Session detail and
  calendar dots use `TomatoDot` good/bad artwork (or a quiet hollow ring when none).
- `DesignSystemGallery` (DEBUG preview) renders every token and component in light and dark.

## 8. App blocking (Screen Time)

- `FamilyActivityPicker` lets the user choose apps/categories to shield once; selections are
  persisted as `FamilyActivitySelection` in `UserDefaults` (opaque token data).
- On focus start: `ManagedSettingsStore` applies a shield to the selected apps.
- On stop, completion, or break: shield is cleared.
- Without the FamilyControls entitlement or authorization, the settings row explains the
  requirement and the rest of the app works unchanged.

## 9. Widgets, Live Activity & Intents

- **Live Activity + Dynamic Island** — running focus/break countdown, progress, daily
  completed count, end intent, adapted from `DzikrAlarmLiveActivity`. The baseline focus
  alarm card already ships with the engine (#8): lock-screen countdown in the category tint
  with an End button, and compact/minimal/expanded Dynamic Island states; progress, daily
  totals, and breaks arrive with #22.
- **Lock Screen widget** — today's tomatoes and total focus minutes.
- **Home Screen widget** — interactive: start the selected category's session via an
  `AppIntent`, plus a tomato/streak glance.
- Shared `AppIntents` live in `Shared/` so the widget and the app agree on identifiers.

## 10. Testing strategy

- **Unit tests (Swift Testing)** cover pure domain logic: tomato rules (good/bad/none and
  the 5-minute threshold, never changed by category), size curve, break planner, session clock,
  stats aggregation (overall and per-category good/bad counts, session counts, all-time
  summary), summary snapshot/rows/shares/deltas/averages/chart buckets and points (hourly day
  buckets including 23- and 25-hour DST days, week/month/year buckets)/per-category tomatoes/
  session list/recent activity/gentle streak/navigation, summary reference labels and
  formatting (period and tile titles, subtitles, metric segments, compact durations, axis
  scale and ticks, 12-hour hour labels, bucket titles, delta and streak copy, row
  accessibility labels, empty states), tomato artwork names and asset loading, timeline
  builder, week timeline (boundaries, clipping across midnight, DST weeks, titles), day-block
  lanes, calendar formatting, compact durations, streak, manual entries and their validation,
  the `WeekSession(session:)` bridge, and settings formatting/validation (reference copy,
  option lists, nearest-option clamping, `25min`/`Stopwatch`/pile-range labels, version
  formatting, category-name rules, next sort order) — plus persistence: model defaults and
  round-trips, `AppSettings` defaults/fallbacks, idempotent category seeding, and settings
  category edits (append order, archiving, safe delete keeping sessions). Each persistence test
  gets a fresh in-memory `ModelContainer` and an isolated `UserDefaults` suite
  (`TestSupport.swift`). The session engine is tested the same way with a fake
  `AlarmScheduling`, a hand-moved clock, and an isolated defaults suite: start, stop,
  complete-once, Live Activity end signal, and every restore case
  (`FocusSessionControllerTests`).
- **Manual test plans** for hardware-bound features documented in PRs: AlarmKit alerts with
  the app killed, Live Activity/Dynamic Island, Screen Time shielding, accelerometer physics,
  widget taps.
- CI runs `xcodebuild build` + `xcodebuild test` for the `FocusNgaji` scheme on an iOS
  Simulator for every PR; `FocusNgajiTests` is a unit test bundle hosted in `FocusNgaji.app`.

## 11. Risks & mitigations

| Risk | Mitigation |
|------|------------|
| AlarmKit pause semantics / rescheduling | Closed by M2-1 spike (`docs/spikes/alarmkit-pause.md`): AlarmKit does support native pause/resume, but pause is out of v1 scope (S-06) — notes kept as reference. Extend remains cancel + reschedule with the stored remaining time. |
| FamilyControls entitlement approval can take time | Request the entitlement early (Apple form) with the developer team; keep blocking isolated behind one service and make the rest of the app independent. |
| SpriteKit gesture conflicts with page swiping | Resolved in #16: touches on tomatoes stay with `TomatoScene` (drag/throw); empty-space touches are forwarded as window-coordinate pan callbacks to `PagerCanvasController`. Non-home pages use a simultaneous global `DragGesture` only for their return swipe. Pure geometry covered by `PagerLayoutTests`; touch feel verified manually on device. |
| GitHub-hosted macOS runners may lag behind Xcode 27 / iOS 27.2 | CI picks the newest available Xcode; the build step is gated on SDK availability instead of failing silently (E-06). |
| New Xcode project format (`project.xcproj`) in CI and tooling | Validated by CI on the `xcode-27` runner (Xcode 27.3): build + tests pass, and Xcode 27's `xcrun xcodeproj` tool edits the format natively. Fall back to a classic `project.pbxproj` only if a future runner blocks the format. |
| Battery from accelerometer + SpriteKit | Stop motion updates and pause the scene whenever Home is hidden, the picker is open, or the app is backgrounded (same as Dzikr). |

## 12. Reuse map from Dzikr Tracking

| Dzikr Tracking | FocusNgaji |
|----------------|------------|
| `FocusSession` (SwiftData model) | Extended with category, manual-entry, and elapsed-time fields |
| `FocusSessionController` | Base for start/stop/complete/restore; adds extend, break flow |
| `AlarmScheduler` | Same AlarmKit wrapper with FocusNgaji metadata & tint colors |
| `Shared/DzikrAlarmMetadata`, `EndFocusIntent` | `FocusAlarmMetadata`, end intent, start intent |
| `GameScene` in `ContentView.swift` | `TomatoScene` with good/bad asset tomatoes, drag/throw, paged home |
| `FocusView`, `HoldToStopControl` | Focus screen and hold-to-stop control (no pause control, S-06) |
| `DurationPickerView` (ruler + `TomatoSize`) | Ruler picker recolored to palette, good-tomato preview, per-category persistence |
| `ApTheme` dark palette | Replaced by FocusPomo light + dark tokens |
| `DzikrAlarmLiveActivity` | Live Activity + Dynamic Island for focus and breaks |
