import Foundation
import TimacCore
@testable import TimacMac

@MainActor
final class SteppedClock: WallClock {
  var current = Date(timeIntervalSinceReferenceDate: 800_000_000)

  func now() -> Date { current }
}

@MainActor
struct SilentChime: Chime {
  func play() {}
}

@MainActor
func makeController(in directory: TemporaryDirectory, clock: SteppedClock) -> TimerController {
  TimerController(
    clock: clock,
    notifications: UnavailableNotificationScheduler(),
    sessionStore: JSONFileStore<Session>(file: directory.file("session.json")),
    routineStore: JSONFileStore<[Routine]>.list(file: directory.file("routines.json")),
    settingsStore: JSONFileStore<Settings>(file: directory.file("settings.json")),
    history: JSONLinesHistoryStore(file: directory.file("history.jsonl")),
    chime: SilentChime())
}
