# Timac

**More than just a macOS timer app.**

A native macOS menu bar timer. The time of whatever is running lives in the menu bar; click it to start, pause, skip, or stop.

- **Timer**: count down anything from seconds to days. Type `25m`, `1h30m`, `1:30:00`, or `2d`.
- **Stopwatch**: count up, with laps.
- **Pomodoro**: focus and short breaks with a long break every few rounds, cycling until you stop.
- **Focus block**: one long stretch such as 2 or 3 hours.
- **Routine**: a saved sequence of focus and rest blocks, such as 2h work, 20m break, 2h work, 1h break, 2h work. Runs once, several times, or until you stop, and either moves on by itself or waits for you at each boundary.

Every block boundary sends a macOS notification. Timers run on wall-clock time, so they keep going through sleep and through quitting and reopening the app. If the Mac sleeps through an entire block, Timac pauses at that block rather than running the routine without you.

## Build and run

Requires macOS 26 or later and the Swift toolchain from Command Line Tools or Xcode.

```sh
make app       # builds and signs build/Timac.app
make run       # builds, then opens it
make install   # builds, then copies it to /Applications
```

The first launch asks for permission to send notifications. Only one Timac runs at a time: opening it again, from another location or with a `timac://` URL, goes to the copy that is already running.

## Develop

```sh
make test        # unit tests (use this, not bare `swift test`)
make e2e         # launches the built app and checks what the menu bar shows
make snapshots   # renders every screen to PNGs in build/snapshots, off-screen, dark and light
make icon        # redraws Support/Resources/AppIcon.icns
```

`make e2e` reads the menu bar through System Events, so the terminal needs Accessibility access, and it refuses to run while another Timac is open. Architecture and conventions are in `CLAUDE.md`.

## Automation

Timac answers `timac://` URLs, so it can be driven from Shortcuts, Raycast, or a shell:

```sh
open "timac://timer?duration=10m&name=Tea"
open "timac://focus?duration=2h&name=Deep%20Work"
open "timac://routine?name=Deep%20Work%20Day"
open "timac://pomodoro"
open "timac://stopwatch"
open "timac://pause"    # also: resume, toggle, skip, stop, lap
```

## Data

Routines, settings, the running session, and the history log are JSON files in `~/Library/Application Support/Timac`. Set `TIMAC_HOME` to use a different directory. If a file cannot be read, Timac keeps it under a timestamped name next to the original, carries on without it, and says so in the popover.
