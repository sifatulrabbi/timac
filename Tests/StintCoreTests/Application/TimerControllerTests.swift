import Foundation
import Testing
import StintCore

@MainActor
@Suite("Timer controller: sessions")
struct TimerControllerSessionTests {
  @Test func startingATimerPersistsItAndSchedulesItsEnd() async {
    let harness = Harness()
    let controller = await harness.launch()

    #expect(controller.startTimer(duration: 600, name: "Tea"))
    await controller.settle()

    #expect(harness.sessionStore.value?.id == controller.snapshot?.sessionID)
    #expect(harness.notifications.pending.map(\.fireDate) == [t0 + 600])
    #expect(harness.notifications.pending.first?.title == "Tea done")
    #expect(controller.menuBar.text == "10:00")
  }

  @Test func startingAnUnrunnableTimerIsRefused() async {
    let controller = await Harness().launch()

    #expect(!controller.startTimer(duration: 0))
    #expect(controller.snapshot == nil)
  }

  @Test func pausingClearsPendingNotificationsAndResumingReschedulesAtTheNewEnd() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startTimer(duration: 600)

    harness.clock.advance(by: 60)
    controller.pause()
    await controller.settle()
    #expect(harness.notifications.pending.isEmpty)
    #expect(controller.menuBar.isDimmed)

    harness.clock.advance(by: 300)
    controller.toggle()
    await controller.settle()
    #expect(harness.notifications.pending.map(\.fireDate) == [t0 + 900])
  }

  @Test func addingTimeReschedulesTheEnd() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startFocusBlock(duration: 600)

    controller.addTime(300)
    await controller.settle()

    #expect(harness.notifications.pending.map(\.fireDate) == [t0 + 900])
  }

  @Test func stopwatchSchedulesNothingAndRecordsLaps() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startStopwatch()
    harness.clock.advance(by: 30)
    controller.lap()
    await controller.settle()

    #expect(harness.notifications.pending.isEmpty)
    #expect(controller.snapshot?.mode == .stopwatch(laps: [Lap(number: 1, split: 30, total: 30)]))
  }

  @Test func ticksThatChangeNothingDoNotResyncNotifications() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startTimer(duration: 600)
    await controller.settle()
    let replacements = harness.notifications.replaceCount

    await harness.tick(controller, after: 1)
    await harness.tick(controller, after: 1)

    #expect(harness.notifications.replaceCount == replacements)
    #expect(controller.menuBar.text == "09:58")
  }

  @Test func ticksThatChangeNothingDoNotRewriteTheSessionFile() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startRoutine(routine([block("A", 600), block("B", 600)]))
    let saves = harness.sessionStore.saveCount

    await harness.tick(controller, after: 1)
    await harness.tick(controller, after: 1)

    #expect(harness.sessionStore.saveCount == saves)
  }

  @Test func tickThatCrossesABoundaryPersistsTheSession() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startRoutine(routine([block("A", 40), block("B", 600)]))
    let saves = harness.sessionStore.saveCount

    await harness.tick(controller, after: 41)

    #expect(harness.sessionStore.saveCount == saves + 1)
    #expect(harness.sessionStore.value?.snapshot(at: t0 + 41).countdown?.block.name == "B")
  }

  @Test func awayGuardHoldsAcrossRelaunchFromTheSessionSavedAtTheLastStateChange() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startRoutine(routine([block("A", 600), block("B", 300), block("C", 600)]))
    await harness.tick(controller, after: 590)

    var persisted = harness.sessionStore.value
    let eventsAfterALongQuit = persisted?.advance(to: t0 + 1000) ?? []

    #expect(eventsAfterALongQuit.entries.map(\.blockName) == ["A"])
    #expect(persisted?.snapshot(at: t0 + 1000).status == .awaitingUser)
    #expect(persisted?.snapshot(at: t0 + 1000).countdown?.block.name == "B")
  }

  @Test func blockBoundaryIsLoggedToHistory() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startRoutine(routine([block("Work", 60), block("Break", .rest, 30)]))

    await harness.tick(controller, after: 61)

    #expect(harness.history.entries.map(\.blockName) == ["Work"])
    #expect(harness.history.entries.first?.end == t0 + 60)
    #expect(controller.snapshot?.countdown?.block.name == "Break")
  }

  @Test(arguments: [NotificationAuthorization.notDetermined, .denied])
  func boundaryChimesWhenNotificationsAreNotAuthorized(_ authorization: NotificationAuthorization) async {
    let harness = Harness(authorization: authorization)
    let controller = await harness.launch()
    controller.startTimer(duration: 60)

    await harness.tick(controller, after: 60)

    #expect(harness.chime.plays == 1)
  }

  @Test func boundaryDoesNotChimeWhenNotificationsAreAuthorized() async {
    let harness = Harness(authorization: .authorized)
    let controller = await harness.launch()
    controller.startTimer(duration: 60)

    await harness.tick(controller, after: 60)

    #expect(harness.chime.plays == 0)
  }

  @Test func turningNotificationsOffMidSessionStillChimesAtTheNextBoundary() async {
    let harness = Harness(authorization: .authorized)
    let controller = await harness.launch()
    controller.startTimer(duration: 60)
    harness.notifications.status = .denied

    await harness.tick(controller, after: 60)

    #expect(harness.chime.plays == 1)
    #expect(controller.notificationAuthorization == .denied)
  }

  @Test func turningNotificationsOnMidSessionSilencesTheChime() async {
    let harness = Harness(authorization: .denied)
    let controller = await harness.launch()
    controller.startTimer(duration: 60)
    harness.notifications.status = .authorized

    await harness.tick(controller, after: 60)

    #expect(harness.chime.plays == 0)
    #expect(controller.notificationAuthorization == .authorized)
  }

  @Test func skippingIsNotABoundaryThatChimes() async {
    let harness = Harness(authorization: .denied)
    let controller = await harness.launch()
    controller.startRoutine(routine([block("A", 60), block("B", 60)]))

    controller.skip()

    #expect(harness.chime.plays == 0)
    #expect(harness.history.entries.map(\.outcome) == [.skipped])
  }

  @Test func manualBoundaryLeavesNothingPending() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startRoutine(routine([block("A", 60), block("B", 60)], autoAdvance: false))

    await harness.tick(controller, after: 60)

    #expect(controller.snapshot?.status == .awaitingUser)
    #expect(harness.notifications.pending.isEmpty)
  }

  @Test func startingANewSessionReplacesTheCurrentOneAndLogsItsPartialTime() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startFocusBlock(duration: 3_600)
    harness.clock.advance(by: 600)

    controller.startStopwatch()

    #expect(harness.history.entries.map(\.outcome) == [.stopped])
    #expect(harness.history.entries.first?.activeDuration == 600)
    #expect(controller.snapshot?.title == "Stopwatch")
    #expect(controller.lastFinished == nil)
  }

  @Test func finishingReturnsToIdleAndOffersToRunAgain() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startTimer(duration: 60, name: "Tea")

    await harness.tick(controller, after: 61)

    #expect(controller.snapshot == nil)
    #expect(controller.menuBar == .idle)
    #expect(harness.sessionStore.value == nil)
    #expect(harness.notifications.pending.isEmpty)
    #expect(controller.lastFinished?.title == "Tea")
    #expect(controller.lastFinished?.completed == true)

    controller.runAgain()
    #expect(controller.snapshot?.title == "Tea")
    #expect(controller.lastFinished == nil)
  }

  @Test func skippingTheLastBlockIsNotACompletedSession() async {
    let controller = await Harness().launch()
    controller.startTimer(duration: 600, name: "Tea")

    controller.skip()

    #expect(controller.lastFinished?.completed == false)
  }

  @Test func namesFromOutsideAreCappedAtOneHundredCharacters() async {
    let harness = Harness()
    let controller = await harness.launch()
    let huge = String(repeating: "n", count: 1_000_000)

    controller.startTimer(duration: 60, name: huge)
    await harness.tick(controller, after: 60)

    #expect(harness.history.entries.first?.blockName.count == Routine.maximumNameLength)
    #expect(harness.history.entries.first?.routineName?.count == Routine.maximumNameLength)
    #expect(Routine.maximumNameLength == 100)
  }

  @Test func startingARoutineCapsItsNamesInTheSession() async {
    let controller = await Harness().launch()
    let long = String(repeating: "r", count: 500)

    controller.startRoutine(routine([block(long, 600)], name: long))

    #expect(controller.snapshot?.title.count == 100)
    #expect(controller.snapshot?.countdown?.block.name.count == 100)
  }

  @Test func savedRoutinesHaveTheirNamesCapped() async {
    let harness = Harness()
    let controller = await harness.launch()
    let long = String(repeating: "x", count: 500)
    var saved = routine([block(long, 600)], name: long)

    controller.createRoutine(saved)
    saved.blocks.append(block(long, 60))
    controller.updateRoutine(saved)

    #expect(harness.routineStore.value?.first?.name.count == 100)
    #expect(harness.routineStore.value?.first?.blocks.map(\.name.count) == [100, 100])
  }

  @Test func stoppingAlsoOffersToRunAgain() async {
    let controller = await Harness().launch()
    controller.startPomodoro()

    controller.stop()

    #expect(controller.snapshot == nil)
    #expect(controller.lastFinished?.title == "Pomodoro")
    #expect(controller.lastFinished?.completed == false)
    controller.dismissSummary()
    #expect(controller.lastFinished == nil)
  }

  @Test func pomodoroUsesTheConfiguredDurations() async {
    let controller = await Harness().launch()
    var settings = controller.settings
    settings.pomodoro.focus = 50 * 60
    controller.updateSettings(settings)

    controller.startPomodoro()

    #expect(controller.snapshot?.countdown?.remaining == 3_000)
  }
}

@MainActor
@Suite("Timer controller: launch")
struct TimerControllerLaunchTests {
  @Test func firstRunSeedsPomodoroAndDeepWorkDay() async {
    let harness = Harness(routines: nil)
    let controller = await harness.launch()

    #expect(controller.routines.map(\.name) == ["Pomodoro", "Deep Work Day"])
    #expect(controller.routines[1].blocks.map(\.duration) == [7_200, 1_200, 7_200, 3_600, 7_200])
    #expect(harness.routineStore.value == controller.routines)
  }

  @Test func anUnreadableRoutinesFileIsNeverOverwrittenBySeeds() async {
    let harness = Harness(routines: nil, routinesAreUnreadable: true)
    let controller = await harness.launch()

    #expect(harness.routineStore.saveCount == 0)
    #expect(controller.routines.map(\.name) == ["Pomodoro", "Deep Work Day"])
  }

  @Test func anUnreadableSettingsFileFallsBackToDefaultsWithoutSaving() async {
    let harness = Harness()
    harness.settingsStore.isUnreadable = true
    let controller = await harness.launch()

    #expect(controller.settings == Settings())
    #expect(harness.settingsStore.saveCount == 0)
  }

  @Test func laterRunsDoNotReseed() async {
    let controller = await Harness(routines: []).launch()

    #expect(controller.routines.isEmpty)
  }

  @Test func restoresTheSessionAdvancesItAndLogsWhatCompletedWithoutReplayingBoundaries() async {
    var saved = started(routine([block("A", 60), block("B", 600)]))
    _ = saved.advance(to: t0 + 30)
    let harness = Harness(at: t0 + 120, authorization: .denied, session: saved)

    let controller = await harness.launch()

    #expect(harness.history.entries.map(\.blockName) == ["A"])
    #expect(harness.chime.plays == 0)
    #expect(controller.snapshot?.countdown?.block.name == "B")
    #expect(harness.notifications.pending.map(\.fireDate) == [t0 + 660])
    #expect(harness.sessionStore.value?.snapshot(at: t0 + 120) == controller.snapshot)
  }

  @Test func sessionThatFinishedWhileAwayIsLoggedAndSummarized() async {
    let harness = Harness(at: t0 + 5_000, session: started(.timer(duration: 600, name: "Tea")))

    let controller = await harness.launch()

    #expect(harness.history.entries.map(\.end) == [t0 + 600])
    #expect(controller.snapshot == nil)
    #expect(controller.lastFinished?.title == "Tea")
    #expect(harness.sessionStore.value == nil)
  }

  @Test func relaunchAfterASessionWriteThatDidNotLandDoesNotDuplicateHistory() async {
    let saved = started(routine([block("A", 60), block("B", 600)]))
    let history = InMemoryHistory()
    let store = SaveThatNeverLands<Session>(saved)
    var focusTotals: [TimeInterval] = []
    for _ in 0..<2 {
      let controller = TimerController(
        clock: FakeClock(t0 + 120), notifications: FakeNotifications(),
        sessionStore: store, routineStore: InMemoryStore([]), settingsStore: InMemoryStore(),
        history: history, chime: FakeChime(), calendar: Harness.utc)
      await controller.settle()
      focusTotals.append(controller.todayFocus)
    }

    #expect(history.entries.map(\.blockName) == ["A"])
    #expect(focusTotals == [120, 120])
  }

  @Test func historyEntriesRecordTheUTCOffsetAtTheirEnd() async {
    var kolkata = Calendar(identifier: .gregorian)
    kolkata.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    let harness = Harness(calendar: kolkata)
    let controller = await harness.launch()
    controller.startTimer(duration: 60)

    await harness.tick(controller, after: 60)

    #expect(harness.history.entries.map(\.utcOffsetSeconds) == [19_800])
    #expect(harness.history.entries.map(\.schemaVersion) == [TimeEntry.currentSchemaVersion])
  }

  @Test func readsNotificationAuthorizationAndCanRequestIt() async {
    let harness = Harness(authorization: .notDetermined)
    let controller = await harness.launch()
    #expect(controller.notificationAuthorization == .notDetermined)

    await controller.requestNotificationAuthorization()

    #expect(controller.notificationAuthorization == .authorized)
  }
}

@MainActor
@Suite("Timer controller: today's focus")
struct TodayFocusTests {
  func entry(_ kind: EntryKind, endingAt end: Date, active: TimeInterval) -> TimeEntry {
    TimeEntry(
      BlockRun(
        sessionID: UUID(), blockName: "x", kind: kind, start: end - active, end: end,
        activeIntervals: [DateInterval(start: end - active, end: end)], outcome: .completed),
      utcOffsetSeconds: 0)
  }

  @Test func focusBlockSpanningMidnightCountsOnlyTodaysPart() async {
    let midnight = Harness.utc.startOfDay(for: t0) + 86_400
    let harness = Harness(at: midnight - 3_600)
    let controller = await harness.launch()
    controller.startFocusBlock(duration: 7_200)

    await harness.tick(controller, after: 3_600 + 600)

    #expect(controller.todayFocus == 600)
  }

  @Test func loggedFocusSpanningMidnightCountsOnlyTodaysPart() async {
    let midnight = Harness.utc.startOfDay(for: t0) + 86_400
    let harness = Harness(at: midnight + 7_200, history: [entry(.focus, endingAt: midnight + 3_600, active: 7_200)])

    let controller = await harness.launch()

    #expect(controller.todayFocus == 3_600)
  }

  @Test func aFocusBlockEndingJustAfterMidnightCountsOnlyItsPartAfterMidnight() async {
    let midnight = Harness.utc.startOfDay(for: t0) + 86_400
    let harness = Harness(at: midnight - 1_000)
    let controller = await harness.launch()
    controller.startRoutine(routine([block("Work", 1_200), block("Break", .rest, 600)]))

    await harness.tick(controller, after: 30)
    await harness.tick(controller, after: 1_200)

    #expect(controller.todayFocus == 200)
  }

  @Test func pausesDoNotCountTowardToday() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startFocusBlock(duration: 3_600)
    harness.clock.advance(by: 100)
    controller.pause()
    harness.clock.advance(by: 500)
    controller.resume()

    await harness.tick(controller, after: 50)

    #expect(controller.todayFocus == 150)
  }

  @Test func countsTodaysFocusHistoryPlusTheRunningFocusBlock() async {
    let today = Harness.utc.startOfDay(for: t0)
    let harness = Harness(history: [
      entry(.focus, endingAt: today + 1_600, active: 1_500),
      entry(.rest, endingAt: today + 120, active: 300),
      entry(.focus, endingAt: today - 60, active: 1_500),
    ])
    let controller = await harness.launch()
    controller.startFocusBlock(duration: 3_600)

    await harness.tick(controller, after: 600)

    #expect(controller.todayFocus == 2_100)
  }

  @Test func completedFocusBlocksAddToTheTotalAndRestDoesNot() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startRoutine(routine([block("Work", 60), block("Break", .rest, 60)]))

    await harness.tick(controller, after: 30)
    await harness.tick(controller, after: 60)

    #expect(controller.todayFocus == 60)
  }

  @Test func everyWayToStartAPlainTimerLogsATimerEntryThatIsNotFocus() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startTimer(duration: 30, name: "Tea")

    await harness.tick(controller, after: 30)

    #expect(harness.history.entries.map(\.kind) == [.timer])
    #expect(controller.todayFocus == 0)
  }

  @Test func totalStartsOverAtMidnight() async {
    let midnight = Harness.utc.startOfDay(for: t0) + 86_400
    let harness = Harness(at: midnight - 30)
    let controller = await harness.launch()
    controller.startRoutine(routine([block("Work", 20), block("Break", .rest, 600)]))

    await harness.tick(controller, after: 20)
    #expect(controller.todayFocus == 20)
    await harness.tick(controller, after: 20)

    #expect(controller.todayFocus == 0)
  }
}

@MainActor
@Suite("Timer controller: routines and settings")
struct RoutineAndSettingsTests {
  let a = routine([block("A", 60)], name: "A")
  let b = routine([block("B", 60)], name: "B")
  let c = routine([block("C", 60)], name: "C")

  @Test func createUpdateAndDeletePersist() async {
    let harness = Harness()
    let controller = await harness.launch()

    controller.createRoutine(a)
    controller.createRoutine(b)
    var renamed = a
    renamed.name = "A2"
    controller.updateRoutine(renamed)
    controller.deleteRoutine(id: b.id)

    #expect(controller.routines.map(\.name) == ["A2"])
    #expect(harness.routineStore.value == controller.routines)
  }

  @Test(arguments: [
    ([0], 3, ["B", "C", "A"]),
    ([2], 0, ["C", "A", "B"]),
    ([0, 1], 3, ["C", "A", "B"]),
    ([1], 1, ["A", "B", "C"]),
  ])
  func reorderFollowsListMoveSemantics(source: [Int], destination: Int, expected: [String]) async {
    let harness = Harness(routines: [a, b, c])
    let controller = await harness.launch()

    controller.moveRoutines(fromOffsets: IndexSet(source), toOffset: destination)

    #expect(controller.routines.map(\.name) == expected)
    #expect(harness.routineStore.value?.map(\.name) == expected)
  }

  @Test func settingsPersistAndDriveTheMenuBar() async {
    let harness = Harness()
    let controller = await harness.launch()
    controller.startFocusBlock(duration: 1_500)

    controller.updateSettings(Settings(menuBar: MenuBarSettings(showsSeconds: false)))

    #expect(harness.settingsStore.value?.menuBar.showsSeconds == false)
    #expect(controller.menuBar.text == "25m")
  }

  @Test func settingsWithAPomodoroMissingAFieldKeepTheMenuBarSettings() throws {
    let json = #"{"menuBar":{"showsSeconds":false},"pomodoro":{"focus":3000,"shortBreak":300,"longBreak":900}}"#
    let settings = try JSONDecoder().decode(Settings.self, from: Data(json.utf8))

    #expect(settings.menuBar.showsSeconds == false)
    #expect(settings.pomodoro == PomodoroConfig(focus: 3_000, shortBreak: 300, longBreak: 900, roundsBeforeLongBreak: 4))
  }

  @Test func settingsSavedByAnOlderVersionDecodeWithDefaults() throws {
    let settings = try JSONDecoder().decode(Settings.self, from: Data(#"{"menuBar":{"showsBlockName":true}}"#.utf8))

    #expect(settings == Settings(menuBar: MenuBarSettings(showsSeconds: true, showsBlockName: true), pomodoro: .standard))
  }
}
