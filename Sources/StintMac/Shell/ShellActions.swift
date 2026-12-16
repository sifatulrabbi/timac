import Foundation

@MainActor
struct ShellActions {
  var openMainWindow: () -> Void
  var quit: () -> Void
  var openNotificationSettings: () -> Void
  var isLaunchAtLoginEnabled: () -> Bool
  var setLaunchAtLogin: (Bool) -> Void

  static let inert = ShellActions(
    openMainWindow: {},
    quit: {},
    openNotificationSettings: {},
    isLaunchAtLoginEnabled: { false },
    setLaunchAtLogin: { _ in })
}
