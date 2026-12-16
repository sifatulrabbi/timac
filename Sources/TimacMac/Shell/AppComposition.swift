import Foundation
import TimacCore

@MainActor
enum AppComposition {
  static var calendar: Calendar { .autoupdatingCurrent }

  static func makeController(
    dataDirectory: URL = DataDirectory.resolve(),
    bundleIdentifier: String? = Bundle.main.bundleIdentifier,
    notices: DataFileNotices? = nil
  ) -> TimerController {
    let report: (DataFileIssue) -> Void = { notices?.record($0) }
    func file(_ name: String) -> URL {
      dataDirectory.appending(path: name, directoryHint: .notDirectory)
    }
    let notifications: any NotificationScheduler =
      bundleIdentifier == nil ? UnavailableNotificationScheduler() : UserNotificationScheduler()
    return TimerController(
      clock: SystemClock(),
      notifications: notifications,
      sessionStore: JSONFileStore<Session>(file: file("session.json"), report: report),
      routineStore: JSONFileStore<[Routine]>.list(file: file("routines.json"), report: report),
      settingsStore: JSONFileStore<Settings>(file: file("settings.json"), report: report),
      history: JSONLinesHistoryStore(file: file("history.jsonl")),
      chime: SoundChime(),
      calendar: calendar)
  }
}
