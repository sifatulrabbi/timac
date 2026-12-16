# Stint

Native macOS menu bar timer: countdown timers, stopwatch, Pomodoro, and routines (sequences of focus and rest blocks). Phase 2 will add project and task time tracking on top of the history log. The feature spec for the current phase lives in `.planning/orchestrate/`.

## Toolchain

This machine has Command Line Tools only, no Xcode. There is no `xcodebuild` and no XCTest. Everything goes through SwiftPM and the Makefile.

- `make build` builds all targets.
- `make test` runs the tests. Use it instead of bare `swift test`: it passes the Swift Testing macro plugin path that Command Line Tools does not add on its own.
- `make app` assembles and signs `build/Stint.app`. `make run` opens it. `make e2e` runs the end-to-end smoke test against the built app.
- Tests use Swift Testing (`import Testing`, `@Test`, `#expect`), never XCTest.
- The SDK is macOS 27 with Swift 6.4, newer than most training data. When an API is in doubt, check the `.swiftinterface` files under `xcrun --show-sdk-path` before guessing.
- `ld: warning: search path ... not found` lines in build output are noise from Command Line Tools.
- SwiftUI's `@State` is a macro in this SDK whose plugin (`SwiftUIMacros`) ships only with Xcode, so `@State` fails to compile. Use `@ViewState` (a typealias for the `SwiftUI.State` property wrapper, in `Sources/StintMac/UI/ViewState.swift`). The same applies to any other SwiftUI macro, such as `@Entry` and `#Preview`.
- `make e2e` drives the real app through `stint://` URLs and reads the status item through System Events, so the terminal needs Accessibility access. It refuses to run while another Stint is running.

## Architecture

Three targets, dependencies point inward only.

- `StintCore` is pure Foundation plus Observation: no AppKit, SwiftUI, or UserNotifications. `Domain/` holds value types and the session state machine. `Application/` holds the `TimerController`, the ports it depends on, and presentation logic that is worth testing (menu bar text, duration formatting and parsing).
- `StintMac` holds everything that touches the system: adapters for the ports, the AppKit shell (status item, popover, windows, URL scheme), and SwiftUI views.
- `Stint` is the executable and contains only the entry point.

Rules that keep this healthy:

- Time is never read from the system inside `StintCore`. Every domain operation takes `at: Date`, and the controller gets time from the `Clock` port. The session stores anchor instants and derives elapsed and remaining from them; nothing counts ticks.
- Ports exist only at real boundaries: clock, notifications, persistence, sound. Code with a single in-process caller stays a plain function or type.
- No SwiftPM resources (`Bundle.module`): the generated accessor expects the resource bundle at the `.app` root, which breaks code signing. Assets go into `Contents/Resources` through `scripts/bundle.sh` and are read from `Bundle.main`.
- User data lives under `~/Library/Application Support/Stint`, or under `$STINT_HOME` when that is set. Tests and the e2e script always set `STINT_HOME` to a temp directory.

## Conventions

- No code comments. Say it with a name, a type, or a test.
- Test-first for `StintCore`. Every bug found gets a regression test.
- Conventional commits, no attribution trailers. When committing, stage only the paths you own; other agents may have uncommitted work in the tree.
- Markdown is never hard-wrapped.
