# Roadmap

Milestones map 1:1 to GitHub milestones; each numbered item becomes a GitHub issue with
acceptance criteria and moves across the Kanban board
(**Backlog → Ready → In Progress → In Review → Done**).

## M1 — Foundation

Goal: a buildable, testable skeleton with the design system and data model in place.

| ID | Title | Notes |
|----|-------|-------|
| M1-1 | Scaffold Xcode project (app + widget extension + Shared) | New-format project, bundle ids `safa.FocusNgaji` / `safa.FocusNgaji.FocusNgajiWidget`, iOS 27.2, Info.plist keys (AlarmKit usage). |
| M1-2 | CI: GitHub Actions build + unit tests on every PR | macOS runner, picks newest available Xcode, caches where useful. |
| M1-3 | Design system: FocusPomo palette (light/dark), typography, base components | Tokens, hex color helpers, rounded display font, primary button, chip, card. |
| M1-4 | SwiftData models: `FocusCategory`, `FocusSession`, settings wrapper, default seeding | Includes `elapsedSeconds` and manual-entry fields; seeds four categories once. |
| M1-5 | Pure domain rules + unit tests | `TomatoRules`, `TomatoSize`, `BreakPlanner`, `SessionClock`, `StatsCalculator`, `TimelineBuilder`, `StreakCalculator`, `ManualEntryFactory`. |

## M2 — Session engine & timer

Goal: a real Pomodoro session works end to end, with alarm, extension, breaks, and tomatoes.

| ID | Title | Notes |
|----|-------|-------|
| M2-1 | Spike: AlarmKit pause/resume semantics | Closed: AlarmKit supports native pause/resume, but pause is out of v1 scope (S-06); notes kept as reference. |
| M2-2 | Port session engine from Dzikr: start, stop, complete, restore + AlarmKit | `FocusSessionController`, `AlarmScheduler`, metadata, end intent. |
| M2-3 | Extend +5 min, stopwatch mode, auto-stop on leaving mid-session | No pause (S-06): leaving a session mid-way ends it as a stop. Stopwatch uses a plain stop button. |
| M2-4 | Break flow: offer short/long break, skip, break countdown + alarm | Breaks excluded from stats and pile. |
| M2-5 | Focus screen: large countdown, hold-to-stop | Adapted `FocusView` and `HoldToStopControl`, no pause control, no music icon. |
| M2-6 | Duration picker: ruler, tomato preview, stopwatch, per-category persistence | Adapted from Dzikr; previews the good `tomato` artwork (same for every category, T-01) and keeps the selected numeral in `ink`. |
| M2-7 | Tomato awarding & good/bad rule, including stopwatch decision (O-01) | Spawn once; elapsed time always recorded. Revised Dec 31, 2026 from owner feedback: only two kinds, good (`tomato`, any completed session) and bad (`tomato-failed-2`, stopped/interrupted from 5 minutes up), never split by category. |

## M3 — Home canvas, calendar, summary, settings

Goal: the full four-page experience and the SpriteKit home.

| ID | Title | Notes |
|----|-------|-------|
| M3-1 | `TomatoScene`: physics pile with good/bad asset tomatoes, tilt, drag/throw, haptics, today/week/month | Port of Dzikr `GameScene`; tomatoes draw the smiling/sad `tomato` artwork, never category colours (T-01, T-02); spawn inside the edge loop (#46); pause motion when hidden. |
| M3-2 | Home overlays: duration label, category selector, Start control | Selector shows `Kategori ›` under the timer as a solid `pill` capsule (tap opens chip picker); Start at 25% from bottom as a solid `Palette.button` capsule (V-10 revised); tapping duration opens picker. The Start button is a solid capsule obstacle in `TomatoScene` matching its measured size (H-03), so tomatoes collide and pile on top. |
| M3-3 | `PagerCanvas`: swipe right/up/left pages + back arrow | No hints on home; back arrow on every other page (including the redesigned calendar header since Dec 30, 2026, and the summary header, H-06). Done in #16 with scaffold placeholders; calendar replaced in #17 and redesigned as a day timeline; summary replaced in #19 and restyled to the owner's references in a Jan 2, 2027 follow-up; settings replaced in M3-7 (#20). Swipe directions: right → Settings (left of Home), up → Summary (below Home), left → Calendar (right of Home); Calendar and Settings swapped sides on Dec 30, 2026 (H-05), and Summary moved to swipe up before #19. Drags latch to one axis after an 8 pt dead zone (H-05) and page contents are built once per canvas so drag/settle frames only move cached slabs. |
| M3-4 | Day-timeline calendar: pinned header, week strip, 24-hour timeline, session detail | Done in #17, redesigned after M3 feedback as a day timeline (`DayTimelineView`). Opens on today; pinned header (system scroll-edge blur, solid controls) with back arrow ("Back to Home", H-06), day title, 1 day / 2 days / Week mode menu (previous/next week, Today), and "+"; week strip with joined 2-day pill; scrolling 24-hour timeline with category-tinted solid blocks (V-09 revised; white category name, dark 30% duration) and slim colour bars in week mode; overlapping blocks split into lanes; tapping a block opens `SessionDetailView`. The old session list was dropped in the redesign. Manual entry in M3-5. |
| M3-5 | Manual time entry (form + "+" button) | Done in #18. Category, date & start time, duration 1–600 min; saved as completed session (`isManual = true`) counting for stats, streak, tomatoes; appears in calendar and pile immediately. |
| M3-6 | Summary page: time per category (day/week/month/year), tomato totals, gentle streak | Done in #19 (`SummaryCalculator`, `SummaryFormatting`, `SummaryPage`, `SummaryComponents`, `SummaryFocusChart`, `SummaryDetailView` + five detail views), restyled Jan 2, 2027 to match the owner's summary references 1:1. Pinned header row with back arrow (`chevron.up`, "Back to Home"), `Day ⌄` period pill (Day / Week / Month / Year + Today / This week / This month / This year jump), `All Tags ⌄` category filter pill; scrolling `Summary` title and date line with `<` `>` period chevrons. Cards: **Totals** (`Total Pomodoros` = completed sessions, `Total Focus`); **Pomodoro Details** (`Today's Pomos` / `Abandoned` with count deltas against the previous period, decorative good/bad tomato pile clipped by the card's corners); **Focus Distribution** (`Today's Focus` / `7-Day Avg` with percentage deltas, per-category rows with a proportional category-colour bar + white whole-percent share, bold name, compact duration and per-category good/bad tomato counts — zero counts omitted; summary-only V-05 exception); **Focus Hours** (same metrics + stacked Swift Charts bars, hourly for Day and per day/month otherwise, `Show All` pill); **Gentle Streak** (global, non-punitive copy; kept although not in the references). Every card opens its own full-screen detail page (`.totals`, `.pomodoros`, `.distribution`, `.hours`, `.streak`); `Show All` opens Focus Hours. Detail pages: period totals + previous-period comparison + all-time; session list (newest first, opens `SessionDetailView`); full-width category rows; taller chart + bucket breakdown; streak explanation + 14-day activity grid. Deltas, empty states, VoiceOver labels, DST-safe hourly buckets (23/24/25). Reference `BETA` pill and `FocusPomo PLUS / Try Free` paywall banner omitted; reference `12AM`→`12PM` tick typo corrected. Solid surfaces everywhere (V-10 revised). |
| M3-7 | Settings: durations & cycles, per-category duration, categories CRUD & colors, pile range, about | Done in #20 (`SettingsPage`, `SettingsFormatting`, `SettingsComponents`, `CategoriesView`, `CategoryEditorView`), styled after the owner's tablet FocusPomo Settings screenshots + phone top in a hybrid scope: reference structure/style 1:1 (`Welcome ^_^` + quote, muted section headers, grouped `groupFill` cards, row anatomy, no dividers) with FocusNgaji features only. Sections: **Pomodoro Technique** (Focus Duration for the selected category, Pomodoro Cycle, Short Break, Long Break with reference descriptions), **Categories** (CRUD via `CategoriesView` + `CategoryEditorView`: name validation, V-03 presets + `ColorPicker`, per-category duration, archive/unarchive, delete behind confirmation keeping sessions as "Uncategorised"), **Tomatoes Setting** (pile range Today / This week / This month, H-02, Home reads it live via `@AppStorage`), **App Blocker** (`Coming soon` placeholder for M4-3), **About** (app name, tagline, bundle version `1.0 (1)`). Wheel option sheets with nearest-option clamping. Reference paywall banner, `PLUS`/`NEW` badges and rows without a FocusNgaji feature (Get Support, Notifications, Sync, Date & Time, Language, Apple Health, Support Us) omitted. Localization (en + id) lands in M5-1. |
| M3-8 | Onboarding: two pages once after install; contextual permissions | No language picker, no login. |

## M4 — Widgets, Live Activity & app blocking

Goal: the features that make FocusNgaji feel native and protective.

| ID | Title | Notes |
|----|-------|-------|
| M4-1 | Live Activity + Dynamic Island for focus and breaks | Countdown, progress, daily count, end intent. |
| M4-2 | Lock Screen & Home Screen widgets (interactive start) | App Intents in `Shared/`; tomato/streak glance. |
| M4-3 | Screen Time app blocking: picker, shield on focus, lift on stop/break/end | Graceful degradation without entitlement. |

## M5 — Polish & release prep

Goal: everything a reviewer, recruiter, and App Store reviewer needs.

| ID | Title | Notes |
|----|-------|-------|
| M5-1 | Localization pass (en + id), accessibility labels & Dynamic Type review | Strings catalog, VoiceOver on timer/chips. |
| M5-2 | Empty states, error handling, edge-case review | No categories, denied permissions, interrupted sessions. |
| M5-3 | Visual polish, app icon, launch screen, light/dark audit | Palette compliance check. |
| M5-4 | Portfolio assets: screenshots, GIFs, README final, architecture diagram | Hero image, feature list, build & test instructions. |
| M5-5 | Battery/performance pass | Accelerometer & SpriteKit paused off-screen. |
| M5-6 | TestFlight / App Store readiness | Privacy manifest, App Review notes for Screen Time entitlement. |

## Dependency request (start early, parallel to M1)

- Submit the **FamilyControls entitlement** request to Apple so M4-3 is not blocked at release time.
