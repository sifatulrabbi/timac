import Testing
@testable import StintMac

struct PopoverFocusTests {
  @Test func aRunningSessionOpensOnTheClockSoSpaceCannotSkipOrStop() {
    #expect(PopoverFocus.initial(hasSession: true) == .clock)
  }

  @Test func idleOpensOnTheDurationEntrySoTypingStartsATimer() {
    #expect(PopoverFocus.initial(hasSession: false) == .durationEntry)
  }
}
