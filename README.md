# FocusNgaji

[![CI](https://github.com/AliArRidla/FocusNgaji/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/AliArRidla/FocusNgaji/actions/workflows/ci.yml)

A calm, warm Pomodoro timer and tracker for Qur'an recitation (ngaji), study (hafalan,
murajaah), and reflection (tafsir). Every finished session earns a little tomato in a
physics-driven pile you can tilt, nudge, and throw.

> **Status:** early development. Design decisions, architecture, and the roadmap live in
> [`docs/`](docs/). Screenshots and build instructions will land here as the app takes shape.

## Continuous integration

Every pull request and every push to `main` runs [`ci.yml`](.github/workflows/ci.yml):

1. Picks the newest installed Xcode 27.x on the `xcode-27` arm64 macOS runner.
2. Checks that the runner has an iOS Simulator SDK and an available iPhone simulator
   runtime for the iOS 27.2 deployment target.
3. Builds the `FocusNgaji` scheme (app + widget extension) for that simulator, then runs
   the `FocusNgajiTests` unit tests (Swift Testing) with `xcodebuild test`.

**Fallback (E-06):** if the hosted runner image lacks a new enough iOS SDK or simulator
runtime, the workflow gates the build and test steps. It posts a visible notice and job
summary explaining why they were skipped instead of failing silently.

## Documentation

- [`docs/DECISIONS.md`](docs/DECISIONS.md) — product and engineering decisions (ADR log)
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — planned architecture, data model, risks
- [`docs/ROADMAP.md`](docs/ROADMAP.md) — milestones and issue breakdown
- [`docs/spikes/alarmkit-pause.md`](docs/spikes/alarmkit-pause.md) — AlarmKit pause/resume spike (O-02, closed — pause is not in v1)

## License

[MIT](LICENSE) © 2026 Ali ArRidla
