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
    center.removeAllPendingNotificationRequests()
    for planned in notifications {
      let content = UNMutableNotificationContent()
      content.title = planned.title
      if let body = planned.body { content.body = body }
      content.sound = .default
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

@MainActor
struct UnavailableNotificationScheduler: NotificationScheduler {
  func replacePending(with notifications: [PlannedNotification]) async {}
  func authorization() async -> NotificationAuthorization { .notDetermined }
  func requestAuthorization() async -> NotificationAuthorization { .notDetermined }
}
