import Foundation
import Testing
import TimacCore

@Suite("Wall-clock semantics")
struct WallClockTests {
  @Test func blockEndsAtItsFixedInstantEvenWhenAdvancedLate() {
    let tea = Routine.timer(duration: 600, name: "Tea")
    var session = started(tea)

    #expect(session.advance(to: t0 + 599).isEmpty)
    let events = session.advance(to: t0 + 630)

    #expect(events == [
      .blockEnded(BlockRun(
        sessionID: session.id, routineID: tea.id, routineName: "Tea", blockID: tea.blocks[0].id, blockName: "Tea",
        kind: .timer, plannedDuration: 600,
        start: t0, end: t0 + 600, activeIntervals: [DateInterval(start: t0, end: t0 + 600)], outcome: .completed)),
      .finished(completed: true),
    ])
    #expect(session.isFinished)
  }

  @Test func eachBoundaryInOneAdvanceIsStampedAtItsTrueInstant() {
    var session = started(routine([block("A", 20), block("B", .rest, 20), block("C", 20)]))

    let events = session.advance(to: t0 + 50)

    #expect(events.entries.map(\.end) == [t0 + 20, t0 + 40])
    #expect(events.entries.map(\.blockName) == ["A", "B"])
    #expect(session.countdown(at: t0 + 50)?.block.name == "C")
    #expect(session.countdown(at: t0 + 50)?.remaining == 10)
  }

  @Test func runningBlockEndsAtTheSameInstantAfterRelaunch() throws {
    var session = started(.timer(duration: 600, name: "Tea"))
    _ = session.advance(to: t0 + 100)

    var restored = try relaunched(session)
    let events = restored.advance(to: t0 + 4_000)

    #expect(events.entries.map(\.end) == [t0 + 600])
    #expect(restored.isFinished)
  }
}

@Suite("Pause and resume")
struct PauseResumeTests {
  @Test func pausingFreezesRemainingTime() {
    var session = started(.timer(duration: 600))
    _ = session.pause(at: t0 + 60)

    #expect(session.status(at: t0 + 500) == .paused)
    #expect(session.countdown(at: t0 + 500)?.remaining == 540)
    #expect(session.countdown(at: t0 + 500)?.endsAt == nil)
    #expect(session.advance(to: t0 + 5_000).isEmpty)
  }

  @Test func resumingMovesTheEndForwardByThePausedDuration() {
    var session = started(.timer(duration: 600))
    _ = session.pause(at: t0 + 60)
    _ = session.resume(at: t0 + 360)

    #expect(session.countdown(at: t0 + 360)?.endsAt == t0 + 900)
    #expect(session.advance(to: t0 + 899).isEmpty)
    let entry = session.advance(to: t0 + 900).entries.first
    #expect(entry?.start == t0)
    #expect(entry?.end == t0 + 900)
    #expect(entry?.activeDuration == 600)
  }

  @Test func toggleAlternatesBetweenPausedAndRunning() {
    var session = started(.timer(duration: 600))
    _ = session.toggle(at: t0 + 10)
    #expect(session.status(at: t0 + 10) == .paused)
    _ = session.toggle(at: t0 + 20)
    #expect(session.status(at: t0 + 20) == .running)
  }
}

@Suite("Manual advance")
struct ManualAdvanceTests {
  @Test func finishingABlockWithoutAutoAdvanceAwaitsTheUserAtTheNextBlockStart() {
    var session = started(routine([block("Work", 600), block("Break", .rest, 300)], autoAdvance: false))

    let events = session.advance(to: t0 + 600)

    #expect(events.entries.map(\.outcome) == [.completed])
    #expect(session.status(at: t0 + 700) == .awaitingUser)
    #expect(session.countdown(at: t0 + 700)?.block.name == "Break")
    #expect(session.countdown(at: t0 + 700)?.remaining == 300)
    #expect(session.advance(to: t0 + 5_000).isEmpty)
  }

  @Test func resumingAnAwaitingBlockStartsItAtTheResumeInstant() {
    var session = started(routine([block("Work", 600), block("Break", .rest, 300)], autoAdvance: false))
    _ = session.advance(to: t0 + 600)

    _ = session.resume(at: t0 + 700)

    #expect(session.countdown(at: t0 + 700)?.endsAt == t0 + 1_000)
    #expect(session.advance(to: t0 + 1_000).entries.first?.start == t0 + 700)
  }
}

@Suite("Away guard")
struct AwayGuardTests {
  let day = routine([block("Focus", 1_800), block("Break", .rest, 300), block("Focus", 1_800)])

  @Test func blockInProgressCompletesAndAFollowingBlockThatEndedInTheGapAwaitsTheUser() {
    var session = started(day)
    _ = session.advance(to: t0 + 1_700)

    let events = session.advance(to: t0 + 2_400)

    #expect(events.entries.map(\.end) == [t0 + 1_800])
    #expect(session.status(at: t0 + 2_400) == .awaitingUser)
    #expect(session.countdown(at: t0 + 2_400)?.block.name == "Break")
    #expect(session.countdown(at: t0 + 2_400)?.remaining == 300)
  }

  @Test func followingBlockThatHasNotEndedContinuesOnWallClock() {
    var session = started(day)
    _ = session.advance(to: t0 + 1_700)

    _ = session.advance(to: t0 + 1_920)

    #expect(session.status(at: t0 + 1_920) == .running)
    #expect(session.countdown(at: t0 + 1_920)?.endsAt == t0 + 2_100)
  }

  @Test func gapOfExactlySixtySecondsIsNotAway() {
    var session = started(routine([block("A", 20), block("B", 20), block("C", 30)]))
    _ = session.advance(to: t0 + 10)

    let events = session.advance(to: t0 + 70)

    #expect(events.entries.count == 3)
    #expect(session.isFinished)
  }

  @Test func gapLongerThanSixtySecondsIsAway() {
    var session = started(routine([block("A", 20), block("B", 20), block("C", 30)]))
    _ = session.advance(to: t0 + 10)

    let events = session.advance(to: t0 + 71)

    #expect(events.entries.map(\.blockName) == ["A"])
    #expect(session.status(at: t0 + 71) == .awaitingUser)
    #expect(session.countdown(at: t0 + 71)?.block.name == "B")
  }

  @Test func guardHoldsAcrossRelaunchBecauseTheLastAdvanceIsPersisted() throws {
    var session = started(day)
    _ = session.advance(to: t0 + 1_700)

    var restored = try relaunched(session)
    _ = restored.advance(to: t0 + 2_400)

    #expect(restored.status(at: t0 + 2_400) == .awaitingUser)
    #expect(restored.countdown(at: t0 + 2_400)?.block.name == "Break")
  }
}

@Suite("Backwards clock")
struct BackwardsClockTests {
  @Test func clockBeforeTheBlockStartNeverYieldsNegativeElapsed() {
    var session = started(.timer(duration: 600))

    #expect(session.advance(to: t0 - 100).isEmpty)
    #expect(session.snapshot(at: t0 - 100).elapsed == 0)
    #expect(session.countdown(at: t0 - 100)?.remaining == 600)
  }

  @Test func clockMovingBackwardsDoesNotUncompleteABlock() {
    var session = started(routine([block("A", 10), block("B", 100)]))
    _ = session.advance(to: t0 + 15)

    #expect(session.advance(to: t0 + 5).isEmpty)
    #expect(session.countdown(at: t0 + 5)?.block.name == "B")
    #expect(session.snapshot(at: t0 + 5).elapsed == 0)
  }

  @Test func stoppingBeforeTheBlockStartLogsZeroActiveTimeAndNoNegativeSpan() {
    var session = started(.timer(duration: 600))

    let entry = session.stop(at: t0 - 50).entries.first

    #expect(entry?.activeDuration == 0)
    #expect(entry?.end == t0)
  }

  @Test func lapSplitsAreNeverNegative() {
    var session = startedStopwatch()
    _ = session.lap(at: t0 + 30)
    _ = session.lap(at: t0 + 10)

    #expect(session.laps(at: t0 + 30).map(\.split) == [30, 0])
  }
}

@Suite("Display rounding")
struct DisplayRoundingTests {
  @Test func countdownShowsTheFullDurationAtStartAndZeroOnlyAtTheEnd() {
    let session = started(.timer(duration: 600))

    #expect(session.snapshot(at: t0).clock == ClockReading(seconds: 600, direction: .down))
    #expect(session.snapshot(at: t0 + 0.5).clock.seconds == 600)
    #expect(session.snapshot(at: t0 + 599.5).clock.seconds == 1)
    #expect(session.snapshot(at: t0 + 600).clock.seconds == 0)
  }

  @Test func countUpRoundsDown() {
    let session = startedStopwatch()

    #expect(session.snapshot(at: t0 + 0.9).clock == ClockReading(seconds: 0, direction: .up))
    #expect(session.snapshot(at: t0 + 59.99).clock.seconds == 59)
  }

  @Test func displayChangesOnTheNextWholeSecondOfTheShownValue() {
    let countdown = started(.timer(duration: 600))
    let stopwatch = startedStopwatch()

    #expect(countdown.snapshot(at: t0 + 0.25).timeUntilClockChanges == 0.75)
    #expect(countdown.snapshot(at: t0 + 1).timeUntilClockChanges == 1)
    #expect(stopwatch.snapshot(at: t0 + 0.25).timeUntilClockChanges == 0.75)
  }

  @Test func displayDoesNotChangeWhilePaused() {
    var session = started(.timer(duration: 600))
    _ = session.pause(at: t0 + 1)

    #expect(session.snapshot(at: t0 + 2).timeUntilClockChanges == nil)
  }
}

@Suite("Routine shape in the snapshot")
struct RoutineShapeSnapshotTests {
  @Test func countdownCarriesEveryBlockOfTheRoundSoTheShapeCanBeDrawn() {
    let blocks = [block("Deep Work", 7_200), block("Break", .rest, 1_200), block("Deep Work", 7_200)]
    var session = started(routine(blocks))
    _ = session.advance(to: t0 + 7_200)

    let countdown = session.countdown(at: t0 + 7_200)

    #expect(countdown?.blocks == blocks)
    #expect(countdown?.position.blockIndex == 1)
  }

  @Test func singleTimerIsAShapeOfOneBlock() {
    let session = started(.timer(duration: 600, name: "Tea"))

    #expect(session.countdown(at: t0)?.blocks.map(\.name) == ["Tea"])
  }
}
