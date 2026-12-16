import Foundation

@MainActor
public protocol WallClock {
  func now() -> Date
}

public enum NotificationAuthorization: Sendable, Hashable {
  case notDetermined
  case denied
  case authorized
}

@MainActor
public protocol NotificationScheduler {
  func replacePending(with notifications: [PlannedNotification]) async
  func authorization() async -> NotificationAuthorization
  func requestAuthorization() async -> NotificationAuthorization
}

@MainActor
public protocol ValueStore<Value> {
  associatedtype Value
  func load() -> Value?
  func save(_ value: Value?)
}

@MainActor
public protocol HistoryStore {
  func append(_ entry: TimeEntry)
  func entries(endingIn interval: DateInterval) -> [TimeEntry]
}

@MainActor
public protocol Chime {
  func play()
}
