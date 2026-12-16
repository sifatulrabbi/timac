import Foundation
import TimacCore

@MainActor
final class FakeClock: WallClock {
  var current: Date

  init(_ current: Date) { self.current = current }

  func now() -> Date { current }

  func advance(by seconds: TimeInterval) { current += seconds }
}

@MainActor
final class FakeNotifications: NotificationScheduler {
  var pending: [PlannedNotification] = []
  var replaceCount = 0
  var status: NotificationAuthorization
  var statusAfterRequest: NotificationAuthorization

  init(status: NotificationAuthorization = .authorized, statusAfterRequest: NotificationAuthorization = .authorized) {
    self.status = status
    self.statusAfterRequest = statusAfterRequest
  }

  func replacePending(with notifications: [PlannedNotification]) async {
    pending = notifications
    replaceCount += 1
  }

  func authorization() async -> NotificationAuthorization { status }

  func requestAuthorization() async -> NotificationAuthorization {
    status = statusAfterRequest
    return status
  }
}

@MainActor
final class InMemoryStore<Value>: ValueStore {
  var value: Value?
  var isUnreadable = false
  var saveCount = 0

  init(_ value: Value? = nil) { self.value = value }

  func load() -> Stored<Value> {
    if isUnreadable { return .unreadable }
    return value.map(Stored.found) ?? .missing
  }

  func save(_ value: Value?) {
    self.value = value
    saveCount += 1
  }
}

@MainActor
final class SaveThatNeverLands<Value>: ValueStore {
  let value: Value?

  init(_ value: Value?) { self.value = value }

  func load() -> Stored<Value> { value.map(Stored.found) ?? .missing }

  func save(_ value: Value?) {}
}

@MainActor
final class InMemoryHistory: HistoryStore {
  var entries: [TimeEntry]

  init(_ entries: [TimeEntry] = []) { self.entries = entries }

  func append(_ entry: TimeEntry) {
    guard !entries.contains(where: { $0.id == entry.id }) else { return }
    entries.append(entry)
  }

  func entries(endingIn interval: DateInterval) -> [TimeEntry] {
    entries.filter { interval.start <= $0.end && $0.end < interval.end }
  }
}

@MainActor
final class FakeChime: Chime {
  var plays = 0

  func play() { plays += 1 }
}

@MainActor
struct Harness {
  static let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
  }()

  let clock: FakeClock
  let notifications: FakeNotifications
  let sessionStore: InMemoryStore<Session>
  let routineStore: InMemoryStore<[Routine]>
  let settingsStore: InMemoryStore<Settings>
  let history: InMemoryHistory
  let chime = FakeChime()
  let calendar: Calendar

  init(
    at instant: Date = t0,
    authorization: NotificationAuthorization = .authorized,
    session: Session? = nil,
    routines: [Routine]? = [],
    routinesAreUnreadable: Bool = false,
    history: [TimeEntry] = [],
    calendar: Calendar = Harness.utc
  ) {
    clock = FakeClock(instant)
    notifications = FakeNotifications(status: authorization)
    sessionStore = InMemoryStore(session)
    routineStore = InMemoryStore(routines)
    routineStore.isUnreadable = routinesAreUnreadable
    settingsStore = InMemoryStore()
    self.history = InMemoryHistory(history)
    self.calendar = calendar
  }

  func launch() async -> TimerController {
    let controller = TimerController(
      clock: clock, notifications: notifications,
      sessionStore: sessionStore, routineStore: routineStore, settingsStore: settingsStore,
      history: history, chime: chime, calendar: calendar)
    await controller.settle()
    return controller
  }

  func tick(_ controller: TimerController, after seconds: TimeInterval) async {
    clock.advance(by: seconds)
    controller.tick()
    await controller.settle()
  }
}
