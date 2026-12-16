import Foundation

@MainActor
package struct ShellActions {
  var openMainWindow: () -> Void
  var quit: () -> Void
  var openNotificationSettings: () -> Void
  var isLaunchAtLoginEnabled: () -> Bool
  var setLaunchAtLogin: (Bool) -> Void

  package static let inert = ShellActions(
    openMainWindow: {},
    quit: {},
    openNotificationSettings: {},
    isLaunchAtLoginEnabled: { false },
    setLaunchAtLogin: { _ in })
}
