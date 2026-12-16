import Foundation
import StintCore
import Testing
@testable import StintMac

@MainActor
final class MenuBarLoopTests {
  let directory = TemporaryDirectory()
  let clock = SteppedClock()
  var rendered: [String?] = []
  var scheduled: [TimeInterval?] = []

  func startLoop(on controller: TimerController) -> MenuBarLoop {
    let loop = MenuBarLoop(
      controller: controller,
      render: { [unowned self] in rendered.append($0.text) },
      schedule: { [unowned self] in scheduled.append($0) })
    loop.start()
    return loop
  }

  func letObservationCatchUp() async {
    for _ in 0..<50 { await Task.yield() }
  }

  @Test func idleRendersOnceAndDoesNotTick() async {
    let controller = makeController(in: directory, clock: clock)
    let loop = startLoop(on: controller)
    await letObservationCatchUp()

    #expect(rendered == [nil])
    #expect(scheduled == [nil])
    withExtendedLifetime(loop) {}
  }

  @Test func eachTickRendersAndSchedulesExactlyOnce() async {
    let controller = makeController(in: directory, clock: clock)
    let loop = startLoop(on: controller)
    controller.startTimer(duration: 600, name: "Tea")
    await letObservationCatchUp()

    for _ in 0..<3 {
      clock.current += 1
      controller.tick()
      await letObservationCatchUp()
    }

    #expect(rendered == [nil, "10:00", "09:59", "09:58", "09:57"])
    #expect(scheduled == [nil, 1, 1, 1, 1])
    withExtendedLifetime(loop) {}
  }

  @Test func stoppingStopsTheTicking() async {
    let controller = makeController(in: directory, clock: clock)
    let loop = startLoop(on: controller)
    controller.startTimer(duration: 600)
    await letObservationCatchUp()

    controller.stop()
    await letObservationCatchUp()

    #expect(scheduled.last == .some(nil))
    #expect(rendered.last == .some(nil))
    withExtendedLifetime(loop) {}
  }
}
