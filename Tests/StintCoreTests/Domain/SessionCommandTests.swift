import Foundation
import Testing
import StintCore

@Suite("Session commands")
struct SessionCommandTests {
  let workDay = routine([block("Work", 600), block("Break", .rest, 300), block("Wrap", 600)])

  @Test func addingTimeMovesTheEndOfTheCurrentBlock() {
    var session = started(.timer(duration: 600))

    _ = session.addTime(120, at: t0 + 60)

    #expect(session.countdown(at: t0 + 60)?.endsAt == t0 + 720)
  }

  @Test func addingNegativeTimeShortensTheBlock() {
    var session = started(.timer(duration: 600))

    _ = session.addTime(-120, at: t0 + 60)

    #expect(session.countdown(at: t0 + 60)?.remaining == 420)
  }

  @Test func removingMoreThanRemainsCompletesTheBlockAtThatInstant() {
    var session = started(workDay)

    let events = session.addTime(-10_000, at: t0 + 100)

    let entry = events.entries.first
    #expect(entry?.outcome == .completed)
    #expect(entry?.end == t0 + 100)
    #expect(entry?.activeDuration == 100)
    #expect(session.countdown(at: t0 + 100)?.block.name == "Break")
  }

  @Test func removingTimeWhilePausedFloorsRemainingAtZero() {
    var session = started(.timer(duration: 600))
    _ = session.pause(at: t0 + 100)

    _ = session.addTime(-10_000, at: t0 + 200)

    #expect(session.countdown(at: t0 + 200)?.remaining == 0)
    #expect(session.resume(at: t0 + 300).entries.first?.end == t0 + 300)
  }

  @Test func skipLogsTheBlockAsSkippedAndStartsTheNextOneNow() {
    var session = started(workDay)

    let events = session.skip(at: t0 + 120)

    #expect(events.entries.map(\.outcome) == [.skipped])
    #expect(events.entries.first?.activeDuration == 120)
    #expect(session.status(at: t0 + 120) == .running)
    #expect(session.countdown(at: t0 + 120)?.endsAt == t0 + 420)
  }

  @Test func skipWhilePausedLeavesTheNextBlockAwaitingTheUser() {
    var session = started(workDay)
    _ = session.pause(at: t0 + 60)

    _ = session.skip(at: t0 + 120)

    #expect(session.status(at: t0 + 120) == .awaitingUser)
    #expect(session.countdown(at: t0 + 120)?.block.name == "Break")
  }

  @Test func skippingAnAwaitingBlockLogsNothingBecauseItNeverRan() {
    var session = started(routine([block("A", 10), block("B", 10), block("C", 10)], autoAdvance: false))
    _ = session.advance(to: t0 + 10)

    let events = session.skip(at: t0 + 20)

    #expect(events.isEmpty)
    #expect(session.countdown(at: t0 + 20)?.block.name == "C")
    #expect(session.status(at: t0 + 20) == .awaitingUser)
  }

  @Test func skippingTheLastBlockFinishesTheSessionWithoutCompletingIt() {
    var session = started(.timer(duration: 600))

    let events = session.skip(at: t0 + 10)

    #expect(events.last == .finished(completed: false))
    #expect(session.isFinished)
  }

  @Test func skippingTheLastBlockOfARoutineThatRanEveryOtherBlockIsStillNotCompleted() {
    var session = started(routine([block("A", 10), block("B", 10)]))
    _ = session.advance(to: t0 + 10)

    #expect(session.skip(at: t0 + 12).last == .finished(completed: false))
  }

  @Test func finishingTheLastBlockNaturallyCompletesTheSession() {
    var session = started(routine([block("A", 10), block("B", 10)]))
    _ = session.skip(at: t0 + 5)

    #expect(session.advance(to: t0 + 15).last == .finished(completed: true))
  }

  @Test func stopLogsTheBlockAsStoppedPartwayAndFinishes() {
    var session = started(workDay)
    _ = session.pause(at: t0 + 100)
    _ = session.resume(at: t0 + 200)

    let events = session.stop(at: t0 + 250)

    #expect(events == [
      .blockEnded(BlockRun(
        sessionID: session.id, routineID: workDay.id, routineName: "Day", blockID: workDay.blocks[0].id,
        blockName: "Work", kind: .focus, plannedDuration: 600, start: t0, end: t0 + 250,
        activeIntervals: [DateInterval(start: t0, end: t0 + 100), DateInterval(start: t0 + 200, end: t0 + 250)],
        outcome: .stopped)),
      .finished(completed: false),
    ])
  }

  @Test func stoppingWhileAwaitingTheUserLogsNoBlock() {
    var session = started(routine([block("A", 10), block("B", 10)], autoAdvance: false))
    _ = session.advance(to: t0 + 10)

    #expect(session.stop(at: t0 + 30) == [.finished(completed: false)])
  }

  @Test func commandsAfterFinishingDoNothing() {
    var session = started(.timer(duration: 600))
    _ = session.stop(at: t0 + 10)

    #expect(session.resume(at: t0 + 20).isEmpty)
    #expect(session.skip(at: t0 + 20).isEmpty)
    #expect(session.stop(at: t0 + 20).isEmpty)
    #expect(session.advance(to: t0 + 2_000).isEmpty)
    #expect(session.status(at: t0 + 20) == .finished)
  }

  @Test func commandsProcessPassedBoundariesFirst() {
    var session = started(workDay)

    let events = session.pause(at: t0 + 630)

    #expect(events.entries.map(\.blockName) == ["Work"])
    #expect(session.countdown(at: t0 + 630)?.block.name == "Break")
    #expect(session.countdown(at: t0 + 700)?.remaining == 270)
  }
}

@Suite("Routine position and repetition")
struct RepetitionTests {
  @Test func runningTwiceRepeatsTheBlocksThenFinishes() {
    var session = started(routine([block("A", 10), block("B", 10)], repetition: .times(2)))

    #expect(session.countdown(at: t0 + 25)?.position == RoutinePosition(blockIndex: 0, blockCount: 2, cycleIndex: 0, cycleCount: 2))
    let events = session.advance(to: t0 + 40)

    #expect(events.entries.map(\.blockName) == ["A", "B", "A", "B"])
    #expect(events.last == .finished(completed: true))
  }

  @Test func positionTracksTheCycle() {
    var session = started(routine([block("A", 10), block("B", 10)], repetition: .times(2)))
    _ = session.advance(to: t0 + 25)

    #expect(session.countdown(at: t0 + 25)?.position == RoutinePosition(blockIndex: 0, blockCount: 2, cycleIndex: 1, cycleCount: 2))
  }

  @Test func foreverWrapsTheLastBlockToTheFirst() {
    let session = started(routine([block("A", 10), block("B", 10)], repetition: .forever))
    var advanced = session
    _ = advanced.advance(to: t0 + 15)

    #expect(advanced.countdown(at: t0 + 15)?.next?.name == "A")
    #expect(advanced.countdown(at: t0 + 15)?.position.cycleCount == nil)
  }

  @Test func theLastBlockHasNoNext() {
    let session = started(.timer(duration: 600))

    #expect(session.countdown(at: t0)?.next == nil)
  }

  @Test func snapshotNamesTheNextBlockAndWhetherItStartsOnItsOwn() {
    let manual = started(routine([block("A", 10), block("B", 10)], autoAdvance: false))

    #expect(manual.countdown(at: t0)?.next?.name == "B")
    #expect(manual.countdown(at: t0)?.nextStartsAutomatically == false)
  }

  @Test func blockProgressIsTheActiveFractionOfTheBlock() {
    let session = started(.timer(duration: 600))

    #expect(session.countdown(at: t0 + 150)?.progress == 0.25)
  }

  @Test(arguments: [
    Routine(name: "Empty", blocks: []),
    routine([block("A", 10)], repetition: .times(0)),
    routine([block("A", 0)], repetition: .forever),
    routine([block("A", -5)]),
  ])
  func unrunnableRoutinesCannotStart(_ routine: Routine) {
    #expect(Session.start(.routine(routine), at: t0) == nil)
  }
}

@Suite("Stopwatch")
struct StopwatchTests {
  @Test func elapsedExcludesPauses() {
    var session = startedStopwatch()
    _ = session.pause(at: t0 + 30)
    _ = session.resume(at: t0 + 90)

    #expect(session.snapshot(at: t0 + 100).elapsed == 40)
  }

  @Test func lapsRecordSplitsAndTotals() {
    var session = startedStopwatch()
    _ = session.lap(at: t0 + 30)
    _ = session.lap(at: t0 + 75)

    #expect(session.laps(at: t0 + 80) == [
      Lap(number: 1, split: 30, total: 30),
      Lap(number: 2, split: 45, total: 75),
    ])
  }

  @Test func stopLogsAStopwatchEntry() {
    var session = startedStopwatch()

    let entry = session.stop(at: t0 + 90).entries.first

    #expect(entry == BlockRun(
      sessionID: session.id, blockName: "Stopwatch", kind: .stopwatch,
      start: t0, end: t0 + 90, activeIntervals: [DateInterval(start: t0, end: t0 + 90)], outcome: .stopped))
  }

  @Test func sequenceCommandsDoNothingOnAStopwatch() {
    var session = startedStopwatch()

    #expect(session.skip(at: t0 + 10).isEmpty)
    #expect(session.addTime(60, at: t0 + 10).isEmpty)
    #expect(session.status(at: t0 + 10) == .running)
  }

  @Test func lappingAPausedStopwatchDoesNothing() {
    var session = startedStopwatch()
    _ = session.pause(at: t0 + 10)
    _ = session.lap(at: t0 + 20)

    #expect(session.laps(at: t0 + 20).isEmpty)
  }
}

@Suite("Routine factories")
struct RoutineFactoryTests {
  @Test func defaultPomodoroIsFourRoundsWithALongBreakCyclingForever() {
    let pomodoro = Routine.pomodoro(.standard)

    #expect(pomodoro.blocks.map(\.name) == ["Focus", "Short Break", "Focus", "Short Break", "Focus", "Short Break", "Focus", "Long Break"])
    #expect(pomodoro.blocks.map(\.duration) == [1_500, 300, 1_500, 300, 1_500, 300, 1_500, 900])
    #expect(pomodoro.repetition == .forever)
    #expect(pomodoro.autoAdvance)
  }

  @Test func pomodoroRoundsAreConfigurable() {
    let config = PomodoroConfig(focus: 600, shortBreak: 60, longBreak: 120, roundsBeforeLongBreak: 2)

    #expect(Routine.pomodoro(config).blocks.map(\.duration) == [600, 60, 600, 120])
  }

  @Test func focusBlockIsATimerWhoseKindIsFocus() {
    let deepWork = Routine.focusBlock(duration: 7_200)

    #expect(deepWork.blocks.map(\.kind) == [.focus])
  }

  @Test func aPlainTimerIsNeitherFocusNorRest() {
    #expect(Routine.timer(duration: 600).blocks.map(\.kind) == [.timer])
  }

  @Test func totalDurationCoversEveryCycleAndIsUnknownForever() {
    #expect(routine([block("A", 60), block("B", 30)], repetition: .times(3)).totalDuration == 270)
    #expect(routine([block("A", 60)], repetition: .forever).totalDuration == nil)
  }
}
