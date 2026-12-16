import Foundation
import StintCore
import Testing
@testable import StintMac

struct PendingNotificationsTests {
  let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

  func planned(_ id: String, firesIn seconds: TimeInterval) -> PlannedNotification {
    PlannedNotification(id: id, fireDate: now + seconds, title: "\(id) done", body: nil)
  }

  func pending(_ id: String, firesIn seconds: TimeInterval) -> PendingNotifications.Request {
    PendingNotifications.Request(id: id, fireDate: now + seconds)
  }

  @Test func pausingJustBeforeTheEndRemovesTheRequest() {
    let changes = PendingNotifications.changes(pending: [pending("a", firesIn: 0.2)], planned: [], now: now)

    #expect(changes == .init(remove: ["a"], add: []))
  }

  @Test func aTickOnTheBoundaryKeepsTheUndeliveredRequestForTheBlockThatJustEnded() {
    let next = planned("b", firesIn: 300)

    let changes = PendingNotifications.changes(pending: [pending("a", firesIn: -0.005)], planned: [next], now: now)

    #expect(changes == .init(remove: [], add: [next]))
  }

  @Test func theLastBoundaryKeepsItsRequestWhenNothingFollows() {
    let changes = PendingNotifications.changes(pending: [pending("a", firesIn: 0)], planned: [], now: now)

    #expect(changes == .init(remove: [], add: []))
  }

  @Test func addingTimeReplacesTheRequestUnderTheSameID() {
    let later = planned("a", firesIn: 360)

    let changes = PendingNotifications.changes(pending: [pending("a", firesIn: 300)], planned: [later], now: now)

    #expect(changes == .init(remove: [], add: [later]))
  }

  @Test func skippingRemovesTheRequestForTheSkippedBlock() {
    let next = planned("b", firesIn: 300)

    let changes = PendingNotifications.changes(pending: [pending("a", firesIn: 600)], planned: [next], now: now)

    #expect(changes == .init(remove: ["a"], add: [next]))
  }

  @Test func anUnchangedPlanTouchesNothing() {
    let changes = PendingNotifications.changes(
      pending: [pending("a", firesIn: 300)], planned: [planned("a", firesIn: 300)], now: now)

    #expect(changes == .init(remove: [], add: []))
  }

  @Test func aRequestWithNoKnownFireDateIsNotTreatedAsDue() {
    let changes = PendingNotifications.changes(
      pending: [PendingNotifications.Request(id: "old", fireDate: nil)], planned: [], now: now)

    #expect(changes == .init(remove: ["old"], add: []))
  }
}
