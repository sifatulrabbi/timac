import Foundation
import Testing
import StintCore

@Suite("Duration limit")
struct DurationLimitTests {
  @Test func maximumIsNineHundredNinetyNineDays() {
    #expect(Block.maximumDuration == 999 * 86_400)
  }

  @Test(arguments: ["999d", "998d 23h 59m 60s"])
  func parseAcceptsUpToTheMaximum(text: String) {
    #expect(DurationFormat.parse(text) == Block.maximumDuration)
  }

  @Test(arguments: ["1000d", "999d 1s", "99999999999999999999", "200000000000000d", "23976001", "1e400"])
  func parseRejectsAnythingAboveTheMaximum(text: String) {
    #expect(DurationFormat.parse(text) == nil)
  }

  @Test func routineWithABlockLongerThanTheMaximumIsNotRunnable() {
    let tooLong = routine([block("A", 60), block("B", Block.maximumDuration + 1)])

    #expect(!tooLong.isRunnable)
    #expect(Session.start(.routine(tooLong), at: t0) == nil)
    #expect(Session.start(.routine(.timer(duration: .infinity)), at: t0) == nil)
    #expect(Session.start(.routine(.timer(duration: .nan)), at: t0) == nil)
  }

  @Test func pomodoroWithAHugeLengthIsNotRunnable() {
    let config = PomodoroConfig(focus: 6e21, shortBreak: 300, longBreak: 900, roundsBeforeLongBreak: 4)

    #expect(!Routine.pomodoro(config).isRunnable)
  }

  @Test func pomodoroWithAHugeRoundCountStaysSmall() {
    let config = PomodoroConfig(focus: 1_500, shortBreak: 300, longBreak: 900, roundsBeforeLongBreak: Int.max)

    #expect(Routine.pomodoro(config).blocks.count == 2 * PomodoroConfig.maximumRounds)
  }

  @Test func addingTimeNeverTakesABlockPastTheMaximum() {
    var session = started(.timer(duration: 600))

    _ = session.addTime(1e30, at: t0)

    #expect(session.countdown(at: t0)?.remaining == Block.maximumDuration)
  }

  @Test(arguments: [1e30, -1e30, Double.infinity, -Double.infinity, Double.nan, Double.greatestFiniteMagnitude])
  func clockReadingsAndCompactTextNeverTrap(value: Double) {
    _ = ClockReading(value, direction: .down)
    _ = ClockReading(value, direction: .up)
    _ = DurationFormat.compact(value)
  }

  @Test func clockReadingSaturatesInsteadOfTrapping() {
    #expect(ClockReading(.nan, direction: .down).seconds == 0)
    #expect(ClockReading(-1e30, direction: .down).seconds == 0)
    #expect(ClockReading(1e30, direction: .up).seconds > Int(Block.maximumDuration))
  }

  @Test func aTimerOfTheMaximumLengthRendersInTheMenuBar() async {
    await #expect(processExitsWith: .success) {
      let duration = DurationFormat.parse("999d")!
      let session = Session.start(.routine(.timer(duration: duration)), at: Date())!
      let content = MenuBarContent(snapshot: session.snapshot(at: Date()), settings: MenuBarSettings())
      _ = DurationFormat.compact(duration)
      _ = content.text
    }
  }
}
