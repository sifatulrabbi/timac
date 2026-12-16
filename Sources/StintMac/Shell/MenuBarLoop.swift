import Foundation
import Observation
import StintCore

@MainActor
final class MenuBarLoop {
  private let controller: TimerController
  private let render: (MenuBarContent) -> Void
  private let schedule: (TimeInterval?) -> Void

  init(
    controller: TimerController,
    render: @escaping (MenuBarContent) -> Void,
    schedule: @escaping (TimeInterval?) -> Void
  ) {
    self.controller = controller
    self.render = render
    self.schedule = schedule
  }

  func start() {
    withObservationTracking {
      render(controller.menuBar)
      schedule(controller.snapshot?.timeUntilClockChanges)
    } onChange: { [weak self] in
      Task { @MainActor in self?.start() }
    }
  }
}
