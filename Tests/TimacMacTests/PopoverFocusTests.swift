import TimacCore
import Testing
@testable import TimacMac

struct PopoverFocusTests {
  @Test(arguments: [SessionStatus.running, .paused, .awaitingUser])
  func anActiveSessionPutsFocusOnTheClockSoSpaceCannotPauseSkipOrStop(status: SessionStatus) {
    #expect(PopoverFocus.target(for: status) == .clock)
  }

  @Test func idlePutsFocusOnTheDurationEntrySoTypingStartsATimer() {
    #expect(PopoverFocus.target(for: nil) == .durationEntry)
  }
}
