import AppKit
import SwiftUI
import TimacCore
import Testing
@testable import TimacMac

@MainActor
struct SessionControlsLayoutTests {
  let directory = TemporaryDirectory()
  let clock = SteppedClock()

  func idealWidth(of controller: TimerController) throws -> CGFloat {
    let snapshot = try #require(controller.snapshot)
    return NSHostingView(rootView: SessionControls(controller: controller, snapshot: snapshot).fixedSize()).fittingSize.width
  }

  @Test func aRunningRoutineBlockFitsThePopover() throws {
    let controller = makeController(in: directory, clock: clock)
    controller.startRoutine(Routine.deepWorkDay())
    #expect(controller.snapshot?.countdown?.next != nil)

    #expect(try idealWidth(of: controller) <= PopoverView.contentWidth)
  }

  @Test func waitingToStartANamedBlockFitsThePopover() throws {
    let controller = makeController(in: directory, clock: clock)
    controller.startRoutine(Routine(
      name: "Morning",
      blocks: [
        Block(name: "Warm-up", kind: .rest, duration: 60),
        Block(name: "Deep Work", kind: .focus, duration: 3_600),
        Block(name: "Break", kind: .rest, duration: 600),
      ],
      repetition: .once,
      autoAdvance: false))
    clock.current += 61
    controller.tick()
    #expect(controller.snapshot?.status == .awaitingUser)

    #expect(try idealWidth(of: controller) <= PopoverView.contentWidth)
  }
}
