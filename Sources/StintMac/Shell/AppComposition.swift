import Foundation
import StintCore

@MainActor
enum AppComposition {
  static var calendar: Calendar { .autoupdatingCurrent }

  static func makeController(
    dataDirectory: URL = DataDirectory.resolve(),
    bundleIdentifier: String? = Bundle.main.bundleIdentifier
  ) -> TimerController {
    func file(_ name: String) -> URL {
      dataDirectory.appending(path: name, directoryHint: .notDirectory)
    }
    let notifications: any NotificationScheduler =
      bundleIdentifier == nil ? UnavailableNotificationScheduler() : UserNotificationScheduler()
    return TimerController(
      clock: SystemClock(),
      notifications: notifications,
      sessionStore: JSONFileStore<Session>(file: file("session.json")),
      routineStore: JSONFileStore<[Routine]>.list(file: file("routines.json")),
      settingsStore: JSONFileStore<Settings>(file: file("settings.json")),
      history: JSONLinesHistoryStore(file: file("history.jsonl")),
      chime: SoundChime(),
      calendar: calendar)
  }
}
