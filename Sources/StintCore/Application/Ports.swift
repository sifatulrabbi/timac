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

public enum Stored<Value> {
  case missing
  case found(Value)
  case unreadable

  public var value: Value? {
    if case .found(let value) = self { return value }
    return nil
  }
}

extension Stored: Sendable where Value: Sendable {}
extension Stored: Equatable where Value: Equatable {}

@MainActor
public protocol ValueStore<Value> {
  associatedtype Value
  func load() -> Stored<Value>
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
