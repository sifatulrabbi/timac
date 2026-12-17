import Foundation

@MainActor
package struct ShellActions {
  var openMainWindow: () -> Void
  var openSettings: () -> Void
  var quit: () -> Void
  var openNotificationSettings: () -> Void
  var revealInFinder: (URL) -> Void
  var chooseAudioFile: () -> URL?
  var isLaunchAtLoginEnabled: () -> Bool
  var setLaunchAtLogin: (Bool) -> Void

  package static let inert = ShellActions(
    openMainWindow: {},
    openSettings: {},
    quit: {},
    openNotificationSettings: {},
    revealInFinder: { _ in },
    chooseAudioFile: { nil },
    isLaunchAtLoginEnabled: { false },
    setLaunchAtLogin: { _ in })
}
