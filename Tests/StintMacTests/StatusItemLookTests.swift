import AppKit
import StintCore
import Testing
@testable import StintMac

struct StatusItemLookTests {
  func content(_ activity: MenuBarContent.Activity, text: String? = "Tea 00:07") -> MenuBarContent {
    MenuBarContent(symbolName: "timer", text: text, activity: activity, progress: 0.25, blockKind: .timer)
  }

  @Test func runningShowsTheTimeBesideTheGlyphAndNothingElseToVoiceOver() {
    let look = StatusItemLook(content(.running))

    #expect(look.title == " Tea 00:07")
    #expect(look.imagePosition == .imageLeading)
    #expect(!look.appearsDisabled)
    #expect(look.accessibilityValue == nil)
  }

  @Test func pausedKeepsTheTimeDimsItAndTellsVoiceOver() {
    let look = StatusItemLook(content(.paused))

    #expect(look.title == " Tea 00:07")
    #expect(look.appearsDisabled)
    #expect(look.accessibilityValue == "Paused")
  }

  @Test func waitingAtABoundaryIsDimmedAndToldApartFromPaused() {
    let look = StatusItemLook(content(.awaitingUser, text: "Break 20:00"))

    #expect(look.appearsDisabled)
    #expect(look.accessibilityValue == "Waiting for you")
  }

  @Test func idleShowsTheGlyphAlone() {
    let look = StatusItemLook(.idle)

    #expect(look.title == "")
    #expect(look.imagePosition == .imageOnly)
    #expect(!look.appearsDisabled)
    #expect(look.accessibilityValue == nil)
  }
}
