import Foundation

public struct PomodoroConfig: Codable, Sendable, Hashable {
  public static let maximumRounds = 99

  public var focus: TimeInterval
  public var shortBreak: TimeInterval
  public var longBreak: TimeInterval
  public var roundsBeforeLongBreak: Int

  public init(focus: TimeInterval, shortBreak: TimeInterval, longBreak: TimeInterval, roundsBeforeLongBreak: Int) {
    self.focus = focus
    self.shortBreak = shortBreak
    self.longBreak = longBreak
    self.roundsBeforeLongBreak = roundsBeforeLongBreak
  }

  public static let standard = PomodoroConfig(focus: 25 * 60, shortBreak: 5 * 60, longBreak: 15 * 60, roundsBeforeLongBreak: 4)
}
