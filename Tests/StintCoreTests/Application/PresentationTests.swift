import Foundation
import Testing
import StintCore

@Suite("Duration formatting")
struct DurationFormatTests {
  @Test(arguments: [
    (0, "00:00"), (59, "00:59"), (600, "10:00"), (3_599, "59:59"),
    (3_600, "1:00:00"), (86_399, "23:59:59"),
  ])
  func clockStyleWithSeconds(seconds: Int, expected: String) {
    #expect(DurationFormat.clock(ClockReading(seconds: seconds, direction: .down)) == expected)
  }

  @Test func clockStyleShowsDaysAndHoursFromADayUp() {
    #expect(DurationFormat.clock(ClockReading(seconds: 2 * 86_400 + 3 * 3_600, direction: .up)) == "2d 3h")
  }

  @Test func countdownRoundsUpAtTheShownUnit() {
    #expect(DurationFormat.clock(ClockReading(seconds: 86_401, direction: .down)) == "1d 1h")
    #expect(DurationFormat.clock(ClockReading(seconds: 86_401, direction: .up)) == "1d 0h")
  }

  @Test(arguments: [
    (1_500, ClockReading.Direction.down, "25m"),
    (1_470, .down, "25m"),
    (1_470, .up, "24m"),
    (7_140, .down, "1h 59m"),
    (7_170, .down, "2h 0m"),
    (30, .up, "0m"),
  ])
  func clockStyleWithoutSeconds(seconds: Int, direction: ClockReading.Direction, expected: String) {
    #expect(DurationFormat.clock(ClockReading(seconds: seconds, direction: direction), showingSeconds: false) == expected)
  }

  @Test(arguments: [
    (9_000.0, "2h 30m"), (7_200, "2h"), (1_200, "20m"), (90, "1m 30s"), (45, "45s"),
    (0, "0s"), (93_600, "1d 2h"),
  ])
  func compactStyle(duration: TimeInterval, expected: String) {
    #expect(DurationFormat.compact(duration) == expected)
  }
}

@Suite("Duration parsing")
struct DurationParsingTests {
  @Test(arguments: [
    ("25", 1_500.0), ("25m", 1_500), ("90s", 90), ("1h30m", 5_400), ("1h 30m", 5_400),
    ("1.5h", 5_400), ("2d", 172_800), ("1:30:00", 5_400), ("10:00", 600), (" 5M ", 300),
    ("1.5", 90),
  ])
  func parsesQuickEntry(text: String, expected: TimeInterval) {
    #expect(DurationFormat.parse(text) == expected)
  }

  @Test(arguments: [
    "", "abc", "0", "-5", "5x", "m", "30m1h", "1h1h", "1:60", "1:2:3:4", "1::00", "inf", "1e3", "1.2.3h", "10:", "0:00",
  ])
  func rejectsInvalidInput(text: String) {
    #expect(DurationFormat.parse(text) == nil)
  }
}

@Suite("Menu bar content")
struct MenuBarContentTests {
  let defaults = MenuBarSettings()

  @Test func idleShowsTheSymbolOnly() {
    #expect(MenuBarContent(snapshot: nil, settings: defaults) == MenuBarContent(symbolName: "timer", text: nil, activity: .idle))
  }

  @Test func runningFocusBlockShowsRemainingTime() {
    let session = started(.focusBlock(duration: 1_500))

    let content = MenuBarContent(snapshot: session.snapshot(at: t0 + 0.5), settings: defaults)

    #expect(content == MenuBarContent(symbolName: "brain.head.profile", text: "25:00", activity: .running, progress: 0, blockKind: .focus))
  }

  @Test func countdownReportsBlockProgressForTheGlyph() {
    let session = started(.focusBlock(duration: 1_200))

    #expect(MenuBarContent(snapshot: session.snapshot(at: t0 + 600), settings: defaults).progress == 0.5)
    #expect(MenuBarContent(snapshot: session.snapshot(at: t0 + 1_199), settings: defaults).progress! < 1)
  }

  @Test func progressMovesInWholeStepsSoTheGlyphRedrawsOnlyWhenItVisiblyChanges() {
    let session = started(.focusBlock(duration: 6_000))
    let step = 1 / Double(MenuBarContent.progressSteps)

    let early = MenuBarContent(snapshot: session.snapshot(at: t0 + 10), settings: defaults)
    let later = MenuBarContent(snapshot: session.snapshot(at: t0 + 150), settings: defaults)

    #expect(early.progress == 0)
    #expect(later.progress == step)
  }

  @Test func restBlockReportsItsKindAndStopwatchAndIdleHaveNoProgress() {
    let rest = started(routine([block("Break", .rest, 60)]))

    #expect(MenuBarContent(snapshot: rest.snapshot(at: t0), settings: defaults).blockKind == .rest)
    #expect(MenuBarContent(snapshot: startedStopwatch().snapshot(at: t0 + 5), settings: defaults).progress == nil)
    #expect(MenuBarContent(snapshot: startedStopwatch().snapshot(at: t0 + 5), settings: defaults).blockKind == nil)
    #expect(MenuBarContent.idle.progress == nil)
  }

  @Test func plainTimerReportsTheTimerKindAndSymbol() {
    let tea = MenuBarContent(snapshot: started(.timer(duration: 60, name: "Tea")).snapshot(at: t0), settings: defaults)

    #expect(tea.blockKind == .timer)
    #expect(tea.symbolName == "timer")
  }

  @Test func restBlockAndStopwatchHaveTheirOwnSymbols() {
    let rest = started(routine([block("Break", .rest, 60)]))
    let stopwatch = startedStopwatch()

    #expect(MenuBarContent(snapshot: rest.snapshot(at: t0), settings: defaults).symbolName == "cup.and.saucer")
    #expect(MenuBarContent(snapshot: stopwatch.snapshot(at: t0 + 65), settings: defaults).text == "01:05")
    #expect(MenuBarContent(snapshot: stopwatch.snapshot(at: t0), settings: defaults).symbolName == "stopwatch")
  }

  @Test func pausedAndAwaitingAreDimmedAndToldApart() {
    var paused = started(.timer(duration: 600))
    _ = paused.pause(at: t0 + 1)
    var awaiting = started(routine([block("A", 10), block("B", 10)], autoAdvance: false))
    _ = awaiting.advance(to: t0 + 10)

    let pausedContent = MenuBarContent(snapshot: paused.snapshot(at: t0 + 5), settings: defaults)
    let awaitingContent = MenuBarContent(snapshot: awaiting.snapshot(at: t0 + 15), settings: defaults)

    #expect(pausedContent.isDimmed && pausedContent.activity == .paused)
    #expect(awaitingContent.isDimmed && awaitingContent.activity == .awaitingUser)
    #expect(!MenuBarContent(snapshot: started(.timer(duration: 600)).snapshot(at: t0), settings: defaults).isDimmed)
  }

  @Test func settingsCanHideSecondsAndPrefixTheBlockName() {
    let session = started(.focusBlock(duration: 7_200, name: "Deep Work"))
    let settings = MenuBarSettings(showsSeconds: false, showsBlockName: true)

    #expect(MenuBarContent(snapshot: session.snapshot(at: t0 + 30), settings: settings).text == "Deep Work 2h 0m")
  }

  @Test func stopwatchHasNoBlockNameToPrefix() {
    let session = startedStopwatch()

    #expect(MenuBarContent(snapshot: session.snapshot(at: t0), settings: MenuBarSettings(showsBlockName: true)).text == "00:00")
  }
}

@Suite("Notification plan")
struct NotificationPlanTests {
  @Test func schedulesTheEndOfTheRunningBlockNamingWhatComesNext() {
    let session = started(routine([block("Deep Work", 7_200), block("Break", .rest, 1_200)]))

    #expect(NotificationPlan.notifications(for: session.snapshot(at: t0 + 10)) == [
      PlannedNotification(id: "\(session.id.uuidString)-0-0", fireDate: t0 + 7_200, title: "Deep Work done", body: "Next: Break, 20m"),
    ])
  }

  @Test func lastBlockOfARoutineSaysTheRoutineIsComplete() {
    var session = started(routine([block("A", 10), block("Wrap", 60)]))
    _ = session.advance(to: t0 + 10)

    let notification = NotificationPlan.notifications(for: session.snapshot(at: t0 + 10)).first

    #expect(notification?.title == "Wrap done")
    #expect(notification?.body == "Routine complete")
  }

  @Test func singleTimerSaysOnlyThatItIsDone() {
    let session = started(.timer(duration: 600, name: "Tea"))

    let notification = NotificationPlan.notifications(for: session.snapshot(at: t0)).first

    #expect(notification?.title == "Tea done")
    #expect(notification?.body == nil)
  }

  @Test func manualAdvanceSaysTheNextBlockIsReadyWhenTheUserIs() {
    let session = started(routine([block("Deep Work", 600), block("Break", .rest, 300)], autoAdvance: false))

    #expect(NotificationPlan.notifications(for: session.snapshot(at: t0)).first?.body == "Break is ready when you are")
  }

  @Test func nothingIsPendingWhenPausedAwaitingIdleOrOnAStopwatch() {
    var paused = started(.timer(duration: 600))
    _ = paused.pause(at: t0 + 1)
    var awaiting = started(routine([block("A", 10), block("B", 10)], autoAdvance: false))
    _ = awaiting.advance(to: t0 + 10)

    #expect(NotificationPlan.notifications(for: paused.snapshot(at: t0 + 1)).isEmpty)
    #expect(NotificationPlan.notifications(for: awaiting.snapshot(at: t0 + 10)).isEmpty)
    #expect(NotificationPlan.notifications(for: nil).isEmpty)
    #expect(NotificationPlan.notifications(for: startedStopwatch().snapshot(at: t0)).isEmpty)
  }

  @Test func eachBoundaryHasItsOwnNotificationIDMatchingTheHistoryIDOfTheBlockItAnnounces() {
    var session = started(routine([block("A", 10), block("B", .rest, 10)], repetition: .times(2)))
    var planned: [String] = []
    var logged: [String] = []
    for second in stride(from: 0, to: 40, by: 5) {
      logged += session.advance(to: t0 + Double(second)).entries.map(\.id)
      if let id = NotificationPlan.notifications(for: session.snapshot(at: t0 + Double(second))).first?.id,
        planned.last != id
      {
        planned.append(id)
      }
    }
    logged += session.advance(to: t0 + 40).entries.map(\.id)

    #expect(planned.count == 4)
    #expect(Set(planned).count == 4)
    #expect(planned == logged)
  }

  @Test func laterBoundariesAreNeverPreScheduled() {
    let session = started(routine([block("A", 10), block("B", 10), block("C", 10)]))

    #expect(NotificationPlan.notifications(for: session.snapshot(at: t0)).count == 1)
  }
}
