import os
import ServiceManagement

@MainActor
enum LaunchAtLogin {
  private static let log = Logger(subsystem: "dev.sifatul.timac", category: "launch-at-login")

  static var isEnabled: Bool {
    SMAppService.mainApp.status == .enabled
  }

  static func setEnabled(_ enabled: Bool) {
    do {
      if enabled {
        try SMAppService.mainApp.register()
        if SMAppService.mainApp.status == .requiresApproval {
          SMAppService.openSystemSettingsLoginItems()
        }
      } else {
        try SMAppService.mainApp.unregister()
      }
    } catch {
      log.error("Setting launch at login to \(enabled) failed: \(error, privacy: .public)")
    }
  }
}
