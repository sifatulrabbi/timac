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

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let defaults = PomodoroConfig.standard
    focus = try container.decodeIfPresent(TimeInterval.self, forKey: .focus) ?? defaults.focus
    shortBreak = try container.decodeIfPresent(TimeInterval.self, forKey: .shortBreak) ?? defaults.shortBreak
    longBreak = try container.decodeIfPresent(TimeInterval.self, forKey: .longBreak) ?? defaults.longBreak
    roundsBeforeLongBreak =
      try container.decodeIfPresent(Int.self, forKey: .roundsBeforeLongBreak) ?? defaults.roundsBeforeLongBreak
  }
}
