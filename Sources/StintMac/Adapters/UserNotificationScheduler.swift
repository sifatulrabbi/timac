import Foundation
import os
import StintCore
import UserNotifications

@MainActor
final class UserNotificationScheduler: NSObject, NotificationScheduler, UNUserNotificationCenterDelegate {
  private static let log = Logger(subsystem: "dev.sifatul.stint", category: "notifications")
  private static let minimumDelay: TimeInterval = 0.5
  private let center: UNUserNotificationCenter

  override init() {
    center = UNUserNotificationCenter.current()
    super.init()
    center.delegate = self
  }

  func replacePending(with notifications: [PlannedNotification]) async {
    let pending = await center.pendingNotificationRequests().map(Self.pendingRequest)
    let changes = PendingNotifications.changes(pending: pending, planned: notifications, now: Date())
    if !changes.remove.isEmpty {
      center.removePendingNotificationRequests(withIdentifiers: changes.remove)
    }
    for planned in changes.add {
      let content = UNMutableNotificationContent()
      content.title = planned.title
      if let body = planned.body { content.body = body }
      content.sound = .default
      content.userInfo = [Self.fireDateKey: planned.fireDate.timeIntervalSinceReferenceDate]
      let delay = max(planned.fireDate.timeIntervalSinceNow, Self.minimumDelay)
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
      let request = UNNotificationRequest(identifier: planned.id, content: content, trigger: trigger)
      do {
        try await center.add(request)
      } catch {
        Self.log.error("Scheduling \(planned.id, privacy: .public) failed: \(error, privacy: .public)")
      }
    }
  }

  private static let fireDateKey = "fireDate"

  private static func pendingRequest(_ request: UNNotificationRequest) -> PendingNotifications.Request {
    let fireDate = (request.content.userInfo[fireDateKey] as? Double).map(Date.init(timeIntervalSinceReferenceDate:))
    return PendingNotifications.Request(id: request.identifier, fireDate: fireDate)
  }

  func authorization() async -> NotificationAuthorization {
    Self.authorization(from: await center.notificationSettings().authorizationStatus)
  }

  func requestAuthorization() async -> NotificationAuthorization {
    do {
      _ = try await center.requestAuthorization(options: [.alert, .sound])
    } catch {
      Self.log.error("Requesting authorization failed: \(error, privacy: .public)")
    }
    return await authorization()
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions {
    [.banner, .list, .sound]
  }

  private static func authorization(from status: UNAuthorizationStatus) -> NotificationAuthorization {
    switch status {
    case .authorized, .provisional, .ephemeral: .authorized
    case .denied: .denied
    case .notDetermined: .notDetermined
    @unknown default: .notDetermined
    }
  }
}

enum PendingNotifications {
  struct Request: Hashable {
    let id: String
    let fireDate: Date?
  }

  struct Changes: Equatable {
    var remove: [String]
    var add: [PlannedNotification]
  }

  static func changes(pending: [Request], planned: [PlannedNotification], now: Date) -> Changes {
    let plannedIDs = Set(planned.map(\.id))
    let remove = pending.filter { !plannedIDs.contains($0.id) && !isDue($0, at: now) }.map(\.id)
    let add = planned.filter { !pending.contains(Request(id: $0.id, fireDate: $0.fireDate)) }
    return Changes(remove: remove, add: add)
  }

  private static func isDue(_ request: Request, at now: Date) -> Bool {
    request.fireDate.map { $0 <= now } ?? false
  }
}

@MainActor
struct UnavailableNotificationScheduler: NotificationScheduler {
  func replacePending(with notifications: [PlannedNotification]) async {}
  func authorization() async -> NotificationAuthorization { .notDetermined }
  func requestAuthorization() async -> NotificationAuthorization { .notDetermined }
}
