import Foundation

@MainActor
final class Ticker {
  private static let boundarySlack: TimeInterval = 0.005
  private let onTick: @MainActor () -> Void
  private var timer: Timer?
  private var activity: (any NSObjectProtocol)?

  init(onTick: @escaping @MainActor () -> Void) {
    self.onTick = onTick
  }

  func schedule(after delay: TimeInterval?) {
    timer?.invalidate()
    timer = nil
    guard let delay else {
      endActivity()
      return
    }
    beginActivity()
    let next = Timer(timeInterval: max(delay, 0) + Self.boundarySlack, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.onTick() }
    }
    next.tolerance = 0
    RunLoop.main.add(next, forMode: .common)
    timer = next
  }

  private func beginActivity() {
    guard activity == nil else { return }
    activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep,
      reason: "A Stint session is running and the menu bar shows its live time")
  }

  private func endActivity() {
    guard let activity else { return }
    ProcessInfo.processInfo.endActivity(activity)
    self.activity = nil
  }
}
