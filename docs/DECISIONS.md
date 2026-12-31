# Decisions

Architecture Decision Record (ADR) log for FocusNgaji. Every entry records a decision that
was deliberately made, followed by its consequences. Entries are grouped by area; the
original product grilling happened on 2026-12-26 and is captured here in full.

Status legend: **Accepted** (settled, in force) · **Deferred** (explicitly out of v1) ·
**Open** (not yet decided).

---

## 1. Product & identity

| ID | Decision | Notes |
|----|----------|-------|
| P-01 | **FocusNgaji** is a standalone iOS app, not a mode inside Dzikr Tracking. | Bundle id `safa.FocusNgaji`, widget extension `safa.FocusNgaji.FocusNgajiWidget`. |
| P-02 | Reuse the proven Focus engine from Dzikr Tracking. | `FocusSessionController`, `AlarmScheduler` (AlarmKit), Live Activity plumbing, and the SpriteKit `GameScene` pattern are ported and adapted rather than rewritten from scratch. |
| P-03 | iPhone only, iOS 27.2 (same deployment target as Dzikr Tracking). | New-format Xcode project (`project.xcproj`), Swift 5 language mode. |
| P-04 | No account, no backend. Data lives locally in SwiftData. | iCloud sync is deferred; the model is designed so sync can be added later (UUID identities, no local-only foreign keys). |
| P-05 | Ship at App Store quality: English + Indonesian, following the device language. | Monetization is deferred until the app is in daily use. |
| P-06 | Working name is FocusNgaji; it may change before release. | |

## 2. Sessions & timer

| ID | Decision | Notes |
|----|----------|-------|
| S-01 | A session is **duration + category**. No notes in v1. | Notes were considered and cut to keep starting a session a one-tap action. |
| S-02 | Four built-in categories: **Tilawah, Hafalan, Murajaah, Tafsir**. | Users can add, rename, delete, recolor, and set a per-category focus duration. |
| S-03 | Default timings: 25 min focus, 5 min short break, 20 min long break after 4 cycles. | Cycles and durations are customizable in Settings. |
| S-04 | Modes: countdown, custom countdowns (5–180 min in 5-min steps), and stopwatch. | Mirrors Dzikr's 0/5…180 ruler. |
| S-05 | When a focus session completes, a break is **offered**, not forced. | User can start the break or skip it and start a new session. Long break is offered after the configured number of cycles. |
| S-06 | **No pause in v1** — a session is only started and stopped. | Reversed on 28 Dec 2026 during M2: leaving a session mid-way (alarm cancelled, End from Live Activity, or alarm gone on relaunch) ends it as a stop — `interrupted`, treated exactly like `stopped` (T-07). AlarmKit's pause button stays unused. The AlarmKit pause spike (O-02) is kept as reference only; extend +5 still cancels + reschedules. |
| S-07 | Sessions can be extended by +5 minutes while running or near the end. | Extension reschedules the alarm with the added time. |
| S-08 | Ending a running countdown uses **hold-to-stop** (as in Dzikr). | Stopwatch uses a plain stop button because hold-to-stop is disabled for stopwatches in Dzikr. |
| S-09 | Alarm and completion notifications use AlarmKit + Live Activity. | The alarm rings even when the app is closed or the screen is locked. The sound is the system alarm, never an adhan. |
| S-10 | No background audio, no music icon. | Audio is deferred; the only sound is the session-end alarm. |
| S-11 | No prayer-time awareness. | Avoids location permission and a prayer-times data source; the app is a timer, not a prayer companion. |

## 3. Tomatoes, statistics & manual entries

| ID | Decision | Notes |
|----|----------|-------|
| T-01 | A completed session earns **1 good tomato** — the smiling `tomato` artwork — **for every category**. | Revised Dec 31, 2026 from owner feedback: there are only two tomato kinds, **good** and **bad**, never split or coloured by category. Tomato radius still follows Dzikr's `TomatoSize` curve (5 min = base, 180 min ≈ 3×). |
| T-02 | A session stopped or interrupted after at least **5 minutes** earns a **bad tomato** — the sad `tomato-failed-2` artwork — for every category, and its elapsed time still counts in statistics. | Revised Dec 31, 2026 from owner feedback (replaces the category-coloured full tomato and yellow `#E9B44C` fill, both removed). Under 5 minutes nothing is awarded; the 5-minute threshold is carried over from the earlier yellow rule and is pending owner confirmation. Both images live in the app asset catalog (`FocusNgaji/Resources/Assets.xcassets`) and are mapped by `TomatoArt`. |
| T-03 | Elapsed focus time is always recorded, regardless of tomato outcome. | |
| T-04 | Statistics: time per category by day/week/month/year, total tomatoes, and a **gentle streak** (any day with at least one completed session). | No punitive "streak lost" UI. Implemented in #19 (`SummaryCalculator`, `SummaryFormatting`, `SummaryPage`, `SummaryComponents`, `SummaryTrendChart`): Day / Week / Month / Year menu, All categories filter, totals card (total tomatoes = good + bad, total focus), Tomato details card (good and bad counts with deltas against the previous period, decorative good/bad pile), gentle streak card, and Focus distribution card (period focus and 7-day/daily average with deltas, stacked Swift Charts trend by 3-hour block / day / month, and per-category rows with a proportional category-colour bar carrying the whole-percent share in white, name, and duration — never per-category tomatoes). The category filter applies to totals, rows, chart, and averages but the streak is always global. Reference paywall banners, "BETA", tags, and "Abandoned" wording are omitted; copy stays gentle. The white percentage text on category-colour bars is a summary-only V-05 exception (see V-05). |
| T-05 | History: weekly calendar with colored session blocks, week navigation, session list, session detail. | Timeline blocks and the list describe the same sessions. Implemented in #17 (`WeekTimeline`, `CalendarPage`, `DayBlockLayout`, `SessionDetailView`); redesigned after M3 feedback as a day timeline (`DayTimelineView`): locale week start, opens on today, pinned glass header with a day title, 1 day / 2 days / Week mode menu (previous/next week, Today), week strip, and a scrolling 24-hour timeline whose short blocks reserve at least their drawn height in their lane. Blocks are category-coloured Liquid Glass cards (V-09 revised), overlapping blocks split into equal lanes; tapping a block opens session detail. The old session list was dropped in the redesign — the day timeline is the history surface. |
| T-06 | Manual time entry is in v1. | Category, date & start time, duration. Counts as a completed session for statistics, streak, and tomatoes. Implemented in #18 (`ManualEntryFactory`, `ManualEntryView`): category required, start not in the future, duration 1–600 minutes; saved with `isManual = true`, status `completed`, good tomato, inserted into SwiftData, shown in the calendar's entry week and in the Home pile immediately. |
| T-07 | Session status maps to the tomato outcome: `completed` → **good**, `stopped`/`interrupted` → **bad** from 5 min (else none), `running` → none. The same mapping applies to every category. | `interrupted` behaves exactly like `stopped`: a session the user leaves mid-way is stopped automatically and earns a bad tomato from 5 minutes up, never a good one. Running sessions are excluded from statistics and the timeline until they end. Implemented in `TomatoRules`/`SessionClock`; `StatsSummary` exposes `goodTomatoes` and `badTomatoes` only (no per-category tomato counts). |

## 4. Home & navigation

| ID | Decision | Notes |
|----|----------|-------|
| H-01 | Home is a full-screen SpriteKit scene with a physical tomato pile. | Tomatoes fall on completion, respond to device tilt (accelerometer gravity), can be dragged/thrown, and collide with haptic feedback — same technique as Dzikr's `GameScene`. New tomatoes spawn near the top but always **inside** the edge loop (`TomatoSpawnLayout`, #46): the closed loop collides from both sides, so spawning above the frame would rest the tomato on the outside of the top wall. |
| H-02 | The home pile displays **today**, **this week**, or **this month**, configurable in Settings. | |
| H-03 | Home shows the selected duration (large, rounded, ~92 pt), a single category selector label under it (`Tilawah ›`, like the reference's `Reading ›`), and the Start button. Tapping the selector opens the picker with the horizontally scrollable category chips. | No persistent chips row on Home, matching the FocusPomo reference screenshots. Start button keeps the 25%-from-bottom placement and floats above the tomato pile. Since the Dec 30 feedback the button is also solid: `TomatoScene` carries a static capsule obstacle matching the SwiftUI button's measured size (the same body Dzikr's in-scene Start Focus node uses), so tomatoes collide with it and pile on top instead of passing through (H-01). |
| H-04 | Tapping the duration opens the ruler duration picker with a good-tomato preview and stopwatch option. | The preview uses the smiling `tomato` artwork sized by `TomatoSize` for every category (T-01; category tint removed Dec 31, 2026). A change made there is stored as that category's duration. Switching categories updates the shown time accordingly. The stopwatch copy reads "Earns a bad tomato from 5 minutes." |
| H-05 | Navigation is a four-page canvas swiped from Home: center = Home, swipe right = settings, swipe up = summary, swipe left = weekly calendar. | No navigation hints on Home itself. Content follows the finger, so the settings tile sits to the left of Home, the calendar tile to the right, and summary below; only the four pages exist, and non-home pages move only along their return axis (#16). Calendar and Settings swapped sides on Dec 30, 2026 at the owner's request (settings left, calendar right); each page still returns to Home with a swipe in the opposite direction. Summary was originally revealed by swiping down (tile above Home); revised to swiping up before #19 so the page sits below Home, matching the usual "pull up for more" gesture. Dragging is locked to one axis after an 8 pt dead zone (`PagerLayout.dragAxis` / `lockedTranslation`): Home never slides diagonally, a mostly vertical scroll on Calendar/Summary/Settings never moves those pages, and Calendar and Settings only move horizontally back to Home. |
| H-06 | Every non-home page has a back arrow to return to Home. | Swipe back in the opposite direction also works. The redesigned calendar's pinned header carries a Liquid Glass back arrow (`chevron.left`, "Back to Home") before the day title, alongside the view-mode menu and "+" (added Dec 30, 2026 at the owner's request, resolving the earlier open exception). |
| H-07 | Settings contains: durations & cycles, per-category duration, manage categories & colors, pile range, app blocking, about/version. | No sound settings; language follows the device. |
| H-08 | Two-page onboarding runs once after installation; afterwards the app opens straight to Home. | AlarmKit and Screen Time permissions are requested contextually, the first time they are needed. |

## 5. Supporting features

| ID | Decision | Notes |
|----|----------|-------|
| F-01 | App blocking is in v1 via the Screen Time API (FamilyControls + ManagedSettings). | One global blocked-apps list; shield is active only during a focus session and is lifted during breaks and after the session. Requires Apple's FamilyControls entitlement — an external dependency that must be requested early. Without the entitlement the rest of the app must still work. |
| F-02 | v1 widgets: Live Activity + Dynamic Island, Lock Screen widget, interactive Home Screen widget (start a session; show tomato count). | Control Center, StandBy, and per-category blocking are deferred. |
| F-03 | Daily reminders and daily goals are **not** in v1. | The app should stay a calm tool, not a nagging one. |

## 6. Visual design

| ID | Decision | Notes |
|----|----------|-------|
| V-01 | Color palette follows FocusPomo (extracted from its site CSS), light and dark. | Light: canvas `#F0E9E1`, panel `#F8F4EF`, ink `#40362F`, soft ink `#776A60`, timer `#5E5247`, tomato `#EE7D2B`, button `#615549`, line `#E0D5C9`, pill `#E6DCD0`, screen gradient `#FFE7CF → #FFF3E7 → #FFFFFF`. Dark: canvas `#1C1E28`, panel `#242833`, ink `#FFFFFF`, soft ink `#FFFFFFB3`, button `#FFFFFF24`, line `#FFFFFF1F`, surface `#2F3442`, pill `#FFFFFF1A`, screen gradient `#2C3040 → #242833`. Amended by V-06 (light ink, dark gradient, dark button, new surface/finish tokens). |
| V-02 | Display numerals and titles use SF Pro Rounded; body text uses the system font. | Superseded by V-07. |
| V-03 | Category colors: Tilawah `#EE7D2B`, Hafalan `#7C9A6E`, Murajaah `#6F7FB0`, Tafsir `#C9A45C`. | New categories pick from this palette or a color picker. |
| V-04 | Tokens missing a counterpart in V-01 are derived so every semantic token has both appearances: light `surface` `#FFFFFF` (elevated above `panel`), dark `timer` `#FFFFFFE6` (softer than `ink`, the dark analog of light's `#5E5247` vs `#40362F`, light ink later revised to `#615549` by V-06), `tomato` `#EE7D2B` in both, and `onButton` `#FFFFFF` in both. | Contrast: `onButton` on `button` is 7.2:1 (light) / ≥5.9:1 over the dark gradient (V-06); dark `timer` on `canvas` is 13.7:1. |
| V-05 | Category colours are used for dots, rings, chart bars, and calendar timeline blocks — never as a background for text and never for tomatoes (tomatoes use the good/bad artwork, T-01/T-02). Chips and controls keep `ink` text on `panel`/`pill` surfaces. | White or ink text on the V-03 colours falls below 4.5:1 (white on Tilawah is 2.8:1), so identity comes from the dot/ring/bar instead. Exceptions, both accepted after the owner's references: (1) calendar timeline blocks filled with category-tinted Liquid Glass and white category names (V-09 revised, Dec 30, 2026); (2) summary distribution bars filled with the category colour and the whole-percent share in white inside the bar, with the category name and duration kept in `ink`/`inkSoft` on neutral glass and the same information repeated in the VoiceOver label (added with #19; pending owner confirmation). Chips, pickers, cards, buttons, and every other control keep `ink` text on neutral glass. |
| V-06 | Palette aligned with the FocusPomo reference screenshots. Light `ink` is `#615549` (was `#40362F`; 6.0:1 on canvas, 7.2:1 on `surface`), matching the reference's titles, timer, and primary text. Dark button is `#FFFFFF40` (≈25% white; renders ≈`#5C606A` over the dark gradient, close to the reference's `#56606C`; white label stays ≥5.9:1). Dark screen gradient is `#181A27 → #202632 → #293241` (darker top, lighter bottom, as in the dark reference). New tokens: `groupFill` light `#DDD8D4` / dark `#2A2F3C` for grouped Settings cards, `buttonSheen` light `#FFFFFF24` / dark `#FFFFFF26` and `buttonShade` light `#00000029` / dark `#00000059` for the primary button's sheen and shadow. `inkSoft` is darkened from `#776A60` to `#685C52` so secondary text stays ≥4.5:1 on canvas (5.4:1), pill (4.8:1), and `groupFill` (4.6:1); the reference's `#B5AEA7` (~1.8:1) is not used. | Measured from the reference PNG/JPEG screenshots; dark counterparts not shown in the references are derived. |
| V-07 | **All** UI text uses SF Pro Rounded — titles, labels, body, captions, and numerals (replaces V-02). Timer numerals are 92 pt bold rounded, monospaced digits. Summary metrics use `.title` bold rounded monospaced digits with `.subheadline` rounded semibold unit suffixes. | The reference screens use SF Pro Rounded for every label, including subtitles and descriptions. |
| V-08 | Screen backgrounds: the gradient (`Palette.screenGradient`) is used on **Home only**; every other page sits on the flat `Palette.canvas`. Cards (`CardPanel`) use `Palette.panel` with 28 pt continuous corners, 24 pt padding, and **no outline**; grouped Settings lists use `CardPanel(style: .grouped)` (`Palette.groupFill`). | Matches the reference: gradient home, flat `#EDE9E6` secondary pages, white summary cards, darker grouped Settings cards. Revised before #19: while paging, one shared backdrop cross-fades between the Home gradient and the flat `canvas` (`PagerLayout.backdropBlend`) so screens never meet at a hard seam; at rest Home still shows only the gradient and every other page only the flat `canvas`. Revised Dec 30, 2026 (V-10): cards and controls are Liquid Glass — `CardPanel` draws clear glass (grouped cards tinted with `groupFill`), `PrimaryCapsuleButton` is a `Palette.button`-tinted glass capsule, and the remaining controls are glass shapes; corners stay 28 pt continuous with no outline. |
| V-09 | Category colours may fill chart bars, sparklines, dots, and rings — never tomatoes, which use the good/bad artwork (T-01, T-02, revised Dec 31, 2026). Timeline blocks in the calendar were neutral `panel` cards with a category-colour accent and `ink` text; **revised Dec 30, 2026:** timeline blocks are category-coloured Liquid Glass cards (`tint: colour.opacity(0.85)`, interactive) with the category name in white and the duration in dark 30% text; week mode uses slim colour bars. | Superseded by the owner's calendar redesign (FocusPomo-style day timeline): the neutral-block rule did not match the reference look they wanted. The white-on-category contrast trade-off (1.8–2.4:1) is accepted for blocks and (pending owner confirmation) summary distribution bars only; VoiceOver labels carry the full category, time, duration, and status, and every other control still follows V-05. |
| V-10 | **Liquid Glass is the default surface language on iOS 26+:** controls, cards, and pinned headers use the system `glassEffect` / `scrollEdgeEffectStyle` / `safeAreaBar` (`DesignSystem/LiquidGlass.swift`), with an `ultraThinMaterial`/tint fallback for older systems. `interactive: true` is used for tappable controls; neutral glass keeps `ink` text (V-05). | Adopted Dec 30, 2026 from the owner's feedback ("mostly memakai liquid glass") and the reference screenshots. Backgrounds are unchanged (V-08): gradient Home, flat `canvas` elsewhere. Category-tinted glass appears only on calendar blocks (V-09 revised). |

## 7. Deferred beyond v1

iCloud sync · Apple Watch / iPad / Mac apps · Control Center & StandBy widgets · daily
reminders & goals · prayer-time awareness · per-category app blocking · background
audio/murottal · monetization · iCloud data export.

## 8. Open questions

| ID | Question | Where it gets settled |
|----|----------|-----------------------|
| O-01 | How does stopping a **stopwatch** session count for tomatoes (good vs. bad vs. none)? | **Resolved** in M1-5 (issue #6): a stopwatch can only ever be stopped, so it earns a bad tomato from 5 minutes up and never a good one — the `completed → good` branch is unreachable for stopwatches. `TomatoRules` + tests. |
| O-02 | Exact behavior of pause across app termination and AlarmKit limitations. | **Closed — not adopted** (M2-1, issue #7, `docs/spikes/alarmkit-pause.md`): AlarmKit (iOS 26+) does support native pause/resume (`pause(id:)`/`resume(id:)`, `.paused` state, system pause/resume buttons), but pause was dropped from v1 (S-06), so the engine never pauses an alarm. The spike's findings and device checklist are kept as reference if pause returns. |

## 9. Engineering process

| ID | Decision | Notes |
|----|----------|-------|
| E-01 | Public GitHub repository `AliArRidla/FocusNgaji`, MIT license. | Built as a portfolio piece for iOS roles. |
| E-02 | GitHub Projects (v2) Kanban: **Backlog → Ready → In Progress → In Review → Done**. | Labels: `feat`, `bug`, `design`, `chore`, `docs`, `blocked`. Milestones mirror roadmap phases. |
| E-03 | GitHub Flow. `main` is protected: PR required, CI must pass (no approving review required while solo). | Short-lived branches `feat/…`, `fix/…`, `docs/…`, `chore/…`; Conventional Commits; PR template; squash merge; delete branch after merge. |
| E-04 | Reviews are self-review + AI-assisted review posted as PR comments (GitHub does not allow approving one's own PR). | Review findings are fixed before merge. README states honestly that reviews are AI-assisted, not human. |
| E-05 | Documentation as a deliverable. | README with screenshots/GIFs, features, architecture diagram, build steps, roadmap; `docs/ARCHITECTURE.md`; `docs/DECISIONS.md`; `docs/ROADMAP.md`. |
| E-06 | CI from day one: GitHub Actions on a macOS runner, build + Swift Testing unit tests on every PR. | If the hosted runner lacks the Xcode version needed for iOS 27.2 / the new project format, CI is adapted (select newest available Xcode or gate the build step until supported). |
