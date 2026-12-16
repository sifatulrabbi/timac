import Foundation

public struct Settings: Codable, Sendable, Hashable {
  public var menuBar: MenuBarSettings
  public var pomodoro: PomodoroConfig

  public init(menuBar: MenuBarSettings = MenuBarSettings(), pomodoro: PomodoroConfig = .standard) {
    self.menuBar = menuBar
    self.pomodoro = pomodoro
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let defaults = Settings()
    menuBar = try container.decodeIfPresent(MenuBarSettings.self, forKey: .menuBar) ?? defaults.menuBar
    pomodoro = try container.decodeIfPresent(PomodoroConfig.self, forKey: .pomodoro) ?? defaults.pomodoro
  }
}

public struct SessionSummary: Sendable, Hashable {
  public let title: String
  public let plan: Session.Plan
  public let completed: Bool
}
