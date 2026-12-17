# Timac

Native macOS menu bar timer: countdown timers, stopwatch, Pomodoro, and routines (sequences of focus and rest blocks). Phase 2 will add project and task time tracking on top of the history log. The feature spec for the current phase lives in `.planning/orchestrate/`.

## Toolchain

This machine has Command Line Tools only, no Xcode. There is no `xcodebuild` and no XCTest. Everything goes through SwiftPM and the Makefile.

- `make build` builds all targets.
- `make test` runs the tests. Use it instead of bare `swift test`: it passes the Swift Testing macro plugin path that Command Line Tools does not add on its own.
- `make app` assembles and signs `build/Timac.app` (it builds only the `Timac` product). `make run` opens it, `make install` copies it to `/Applications`. `make e2e` runs the end-to-end smoke test against the built app.
- `make snapshots` renders every popover and window scenario to PNGs in `build/snapshots` (or `SNAPSHOTS_DIR`), off-screen, in dark and light. Read them to check a view change; add a scenario in `Sources/TimacSnapshots/main.swift` for any new state worth seeing. `make icon` redraws `Support/Resources/AppIcon.icns`.
- `swift build -c release` builds every target, including the snapshot tool. Keep it working: the snapshot tool reaches `TimacMac` through `package` access, never `@testable import`, which release builds refuse.
- Tests use Swift Testing (`import Testing`, `@Test`, `#expect`), never XCTest.
- The SDK is macOS 27 with Swift 6.4, newer than most training data. When an API is in doubt, check the `.swiftinterface` files under `xcrun --show-sdk-path` before guessing.
- `ld: warning: search path ... not found` lines in build output are noise from Command Line Tools.
- SwiftUI's `@State` is a macro in this SDK whose plugin (`SwiftUIMacros`) ships only with Xcode, so `@State` fails to compile. Use `@ViewState` (a typealias for the `SwiftUI.State` property wrapper, in `Sources/TimacMac/UI/ViewState.swift`). The same applies to any other SwiftUI macro, such as `@Entry` and `#Preview`.
- `make e2e` drives the real app through `timac://` URLs and reads the status item through System Events, so the terminal needs Accessibility access. It refuses to run while another Timac is running.
- System Events reports the status item's AX title as the real button title, leading space included (`" Tea 04:59"`), as long as nothing calls `setAccessibilityTitle`. Keep it that way so e2e asserts on what is visible; state that VoiceOver should hear beyond the title (paused, waiting) goes in the AX value.
- `open` passes the shell environment to the app it launches, so `TIMAC_HOME=... open -g build/Timac.app` runs a background copy on throwaway data. Use `-g` so nothing comes to the front, and never `open -n` without a URL: a second copy hands off to the first and asks it to show its window.
- Off-screen snapshots draw windows as inactive, so tinted controls (selected segments, switches) come out grey. The tint (`Theme.lamp`, or the block kind's color on a kind picker) only shows in a live, active window.
- An app that is not active cannot have a key window, so keyboard focus inside the popover cannot be observed off-screen. Focus rules live in tested pure functions (`PopoverFocus`); confirming them on screen is a manual step.

## Architecture

Four targets, dependencies point inward only.

- `TimacCore` is pure Foundation plus Observation: no AppKit, SwiftUI, or UserNotifications. `Domain/` holds value types and the session state machine. `Application/` holds the `TimerController`, the ports it depends on, and presentation logic that is worth testing (menu bar text, duration formatting and parsing).
- `TimacMac` holds everything that touches the system: adapters for the ports, the AppKit shell (status item, popover, windows, URL scheme), and SwiftUI views.
- `Timac` is the executable and contains only the entry point.
- `TimacSnapshots` is a developer tool that renders the real views with fake ports. It is not part of `Timac.app`.

Rules that keep this healthy:

- Time is never read from the system inside `TimacCore`. Every domain operation takes `at: Date`, and the controller gets time from the `Clock` port. The session stores anchor instants and derives elapsed and remaining from them; nothing counts ticks.
- Ports exist only at real boundaries: clock, notifications, persistence, sound. Code with a single in-process caller stays a plain function or type.
- No SwiftPM resources (`Bundle.module`): the generated accessor expects the resource bundle at the `.app` root, which breaks code signing. Assets go into `Contents/Resources` through `scripts/bundle.sh` and are read from `Bundle.main`.
- Focus music is a path, kept in settings, to an audio file the user chose. Never bundle or commit audio: the repo is public and the tracks are not ours to redistribute.
- User data lives under `~/Library/Application Support/Timac`, or under `$TIMAC_HOME` when that is set. Tests and the e2e script always set `TIMAC_HOME` to a temp directory. A file that cannot be read is never overwritten: it is set aside under a timestamped name and reported to the popover through `DataFileNotices`.
- The status item has one render path: `MenuBarLoop` observes the controller, renders `StatusItemLook` and schedules the next tick. Event handlers change state and never render directly.
- Only one Timac runs at a time. A later launch finds the earlier one (`SingleInstance`), forwards its URLs or a reopen over a distributed notification (`Handoff`) and quits. For a reopen it also passes activation with `NSRunningApplication.activate(from:)`; without that the earlier copy shows its window but stays inactive, and `NSApp.yieldActivation(to:)` alone was measured not to work for an agent app at launch.

## Conventions

- No code comments. Say it with a name, a type, or a test.
- Test-first for `TimacCore`. Every bug found gets a regression test.
- Conventional commits, no attribution trailers. When committing, stage only the paths you own; other agents may have uncommitted work in the tree.
- Markdown is never hard-wrapped.
