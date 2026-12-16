import Foundation

public struct PlannedNotification: Sendable, Hashable, Identifiable {
  public let id: String
  public let fireDate: Date
  public let title: String
  public let body: String?

  public init(id: String, fireDate: Date, title: String, body: String?) {
    self.id = id
    self.fireDate = fireDate
    self.title = title
    self.body = body
  }
}

public enum NotificationPlan {
  public static func notifications(for snapshot: SessionSnapshot?) -> [PlannedNotification] {
    guard let snapshot, snapshot.status == .running,
      let countdown = snapshot.countdown, let fireDate = countdown.endsAt
    else { return [] }
    let position = countdown.position
    return [
      PlannedNotification(
        id: BlockRun.id(sessionID: snapshot.sessionID, cycleIndex: position.cycleIndex, blockIndex: position.blockIndex),
        fireDate: fireDate,
        title: "\(countdown.block.name) done",
        body: body(for: countdown)),
    ]
  }

  private static func body(for countdown: SessionSnapshot.Countdown) -> String? {
    guard let next = countdown.next else {
      return countdown.position.isSingleRun ? nil : "Routine complete"
    }
    return countdown.nextStartsAutomatically
      ? "Next: \(next.name), \(DurationFormat.compact(next.duration))"
      : "\(next.name) is ready when you are"
  }
}
