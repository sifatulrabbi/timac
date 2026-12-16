import Foundation
import Testing
import StintCore

@Suite("Block runs carry what history needs")
struct BlockRunTests {
  let day = routine([block("Work", 600), block("Break", .rest, 300)], repetition: .times(2))

  @Test func theSameBlockEndingTwiceHasTheSameID() {
    let session = started(day)
    var first = session
    var replay = session

    let once = first.advance(to: t0 + 600).entries
    let again = replay.advance(to: t0 + 650).entries

    #expect(once.map(\.id) == again.map(\.id))
    #expect(once.first?.id == BlockRun.id(sessionID: session.id, cycleIndex: 0, blockIndex: 0))
  }

  func advanceWhileWatched(_ session: inout Session, to end: TimeInterval) -> [BlockRun] {
    stride(from: 30, through: end, by: 30).flatMap { session.advance(to: t0 + $0).entries }
  }

  @Test func everyBlockOfEveryCycleHasItsOwnID() {
    var session = started(day)

    let ids = advanceWhileWatched(&session, to: 1_800).map(\.id)

    #expect(ids.count == 4)
    #expect(Set(ids).count == 4)
  }

  @Test func routineRunsNameTheirRoutineBlockAndPosition() throws {
    var session = started(day)

    let run = try #require(advanceWhileWatched(&session, to: 1_020).last)

    #expect(run.sessionID == session.id)
    #expect(run.routineID == day.id)
    #expect(run.routineName == day.name)
    #expect(run.blockID == day.blocks[1].id)
    #expect(run.blockName == "Break")
    #expect(run.blockIndex == 1)
    #expect(run.cycleIndex == 0)
    #expect(run.plannedDuration == 300)
  }

  @Test func activeIntervalsAreTheRunningSpansWithPausesLeftOut() throws {
    var session = started(.timer(duration: 600))
    _ = session.pause(at: t0 + 100)
    _ = session.resume(at: t0 + 250)

    let run = try #require(session.advance(to: t0 + 2_000).entries.first)

    #expect(run.activeIntervals == [
      DateInterval(start: t0, end: t0 + 100),
      DateInterval(start: t0 + 250, end: t0 + 750),
    ])
    #expect(run.activeDuration == 600)
    #expect(run.start == t0)
    #expect(run.end == t0 + 750)
  }

  @Test func addedTimeShowsAsActiveTimeBeyondThePlan() throws {
    var session = started(.focusBlock(duration: 600))
    _ = session.addTime(300, at: t0 + 10)

    let run = try #require(session.advance(to: t0 + 900).entries.first)

    #expect(run.plannedDuration == 600)
    #expect(run.activeDuration == 900)
  }

  @Test func skippedAndStoppedRunsEndTheirLastIntervalAtTheCommand() {
    var skipped = started(day)
    var stopped = started(day)

    let skip = skipped.skip(at: t0 + 120).entries.first
    let stop = stopped.stop(at: t0 + 90).entries.first

    #expect(skip?.activeIntervals == [DateInterval(start: t0, end: t0 + 120)])
    #expect(stop?.activeIntervals == [DateInterval(start: t0, end: t0 + 90)])
  }

  @Test func stoppingBeforeTheStartHasNoActiveIntervals() {
    var session = started(.timer(duration: 600))

    let run = session.stop(at: t0 - 50).entries.first

    #expect(run?.activeIntervals == [])
    #expect(run?.activeDuration == 0)
  }

  @Test func stopwatchRunIsBlockZeroOfCycleZeroWithNoRoutine() throws {
    var session = startedStopwatch()
    _ = session.pause(at: t0 + 30)
    _ = session.resume(at: t0 + 60)

    let run = try #require(session.stop(at: t0 + 100).entries.first)

    #expect(run.id == BlockRun.id(sessionID: session.id, cycleIndex: 0, blockIndex: 0))
    #expect(run.kind == .stopwatch)
    #expect(run.routineID == nil)
    #expect(run.routineName == nil)
    #expect(run.blockID == nil)
    #expect(run.blockName == "Stopwatch")
    #expect(run.blockIndex == 0)
    #expect(run.cycleIndex == 0)
    #expect(run.plannedDuration == nil)
    #expect(run.activeIntervals == [DateInterval(start: t0, end: t0 + 30), DateInterval(start: t0 + 60, end: t0 + 100)])
    #expect(run.activeDuration == 70)
  }

  @Test func activeIntervalsSurviveRelaunch() throws {
    var session = started(.timer(duration: 600))
    _ = session.pause(at: t0 + 100)
    _ = session.resume(at: t0 + 250)

    var restored = try relaunched(session)
    let run = restored.advance(to: t0 + 2_000).entries.first

    #expect(run?.activeIntervals == [DateInterval(start: t0, end: t0 + 100), DateInterval(start: t0 + 250, end: t0 + 750)])
  }

  @Test func theCurrentBlocksActiveIntervalsRunUpToNow() {
    var session = started(day)
    _ = session.pause(at: t0 + 100)
    _ = session.resume(at: t0 + 200)

    #expect(session.activeIntervals(at: t0 + 300) == [
      DateInterval(start: t0, end: t0 + 100),
      DateInterval(start: t0 + 200, end: t0 + 300),
    ])
  }

  @Test func activeTimeInsideADayCountsOnlyTheOverlap() {
    let intervals = [DateInterval(start: t0 - 100, end: t0 + 50), DateInterval(start: t0 + 100, end: t0 + 400)]

    #expect(intervals.activeDuration(within: DateInterval(start: t0, end: t0 + 200)) == 150)
  }
}
