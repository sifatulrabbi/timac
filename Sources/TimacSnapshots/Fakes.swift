import Foundation
import TimacCore
import TimacMac

@MainActor
final class FixedClock: WallClock {
  var current: Date

  init(_ current: Date) { self.current = current }

  func now() -> Date { current }
}

@MainActor
final class FixedNotifications: NotificationScheduler {
  let status: NotificationAuthorization

  init(_ status: NotificationAuthorization) { self.status = status }

  func replacePending(with notifications: [PlannedNotification]) async {}
  func authorization() async -> NotificationAuthorization { status }
  func requestAuthorization() async -> NotificationAuthorization { status }
}

@MainActor
final class MemoryStore<Value>: ValueStore {
  var value: Value?

  init(_ value: Value? = nil) { self.value = value }

  func load() -> Stored<Value> { value.map(Stored.found) ?? .missing }
  func save(_ value: Value?) { self.value = value }
}

@MainActor
final class MemoryHistory: HistoryStore {
  var entries: [TimeEntry]

  init(_ entries: [TimeEntry]) { self.entries = entries }

  func append(_ entry: TimeEntry) { entries.append(entry) }

  func entries(endingIn interval: DateInterval) -> [TimeEntry] {
    entries.filter { interval.start <= $0.end && $0.end < interval.end }
  }
}

@MainActor
struct SilentChime: Chime {
  func play() {}
}

@MainActor
struct Fixture {
  static let morning: Date = {
    var components = DateComponents()
    (components.year, components.month, components.day, components.hour, components.minute) = (2026, 12, 16, 9, 0)
    return Calendar.current.date(from: components)!
  }()

  let clock = FixedClock(morning)
  let controller: TimerController
  let notices = DataFileNotices(
    directory: FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/Timac"))

  init(authorization: NotificationAuthorization = .authorized, focusEarlierToday: TimeInterval = 0) {
    let history: [TimeEntry] =
      focusEarlierToday > 0
      ? [
        TimeEntry(
          BlockRun(
            sessionID: UUID(), routineName: "Focus", blockName: "Focus", kind: .focus,
            start: Self.morning - focusEarlierToday - 60, end: Self.morning - 60,
            activeIntervals: [DateInterval(start: Self.morning - focusEarlierToday - 60, end: Self.morning - 60)],
            outcome: .completed),
          utcOffsetSeconds: 0)
      ] : []
    controller = TimerController(
      clock: clock,
      notifications: FixedNotifications(authorization),
      sessionStore: MemoryStore<Session>(),
      routineStore: MemoryStore<[Routine]>(),
      settingsStore: MemoryStore<Settings>(),
      history: MemoryHistory(history),
      chime: SilentChime())
  }

  func chooseMusic() {
    var settings = controller.settings
    settings.focusMusic.track = URL(filePath: "/System/Library/Sounds/Glass.aiff")
    controller.updateSettings(settings)
  }

  func advance(by seconds: TimeInterval) {
    let target = clock.current + seconds
    while clock.current < target {
      clock.current = min(clock.current + 30, target)
      controller.tick()
    }
  }

  func settle() async {
    await controller.settle()
    await controller.refreshNotificationAuthorization()
  }
}
