import Foundation

public struct Settings: Codable, Sendable, Hashable {
  public var menuBar: MenuBarSettings
  public var pomodoro: PomodoroConfig
  public var focusMusic: FocusMusicSettings

  public init(
    menuBar: MenuBarSettings = MenuBarSettings(),
    pomodoro: PomodoroConfig = .standard,
    focusMusic: FocusMusicSettings = FocusMusicSettings()
  ) {
    self.menuBar = menuBar
    self.pomodoro = pomodoro
    self.focusMusic = focusMusic
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let defaults = Settings()
    menuBar = try container.decodeIfPresent(MenuBarSettings.self, forKey: .menuBar) ?? defaults.menuBar
    pomodoro = try container.decodeIfPresent(PomodoroConfig.self, forKey: .pomodoro) ?? defaults.pomodoro
    focusMusic = try container.decodeIfPresent(FocusMusicSettings.self, forKey: .focusMusic) ?? defaults.focusMusic
  }
}

public struct SessionSummary: Sendable, Hashable {
  public let title: String
  public let plan: Session.Plan
  public let completed: Bool
}
