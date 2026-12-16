import Testing
@testable import StintMac

struct StatusItemClickTests {
  @Test func aSecondaryClickShowsTheMenu() {
    #expect(StatusItemClick.action(wantsMenu: true, isPopoverShown: true, pressesNow: 7, pressesWhenPopoverClosed: nil) == .showMenu)
  }

  @Test func aClickWhileThePopoverShowsClosesIt() {
    #expect(StatusItemClick.action(wantsMenu: false, isPopoverShown: true, pressesNow: 7, pressesWhenPopoverClosed: 3) == .closePopover)
  }

  @Test func thePressThatAlreadyClosedTheTransientPopoverDoesNotReopenItOnRelease() {
    #expect(StatusItemClick.action(wantsMenu: false, isPopoverShown: false, pressesNow: 7, pressesWhenPopoverClosed: 7) == .nothing)
  }

  @Test func aLaterPressOpensThePopover() {
    #expect(StatusItemClick.action(wantsMenu: false, isPopoverShown: false, pressesNow: 8, pressesWhenPopoverClosed: 7) == .openPopover)
    #expect(StatusItemClick.action(wantsMenu: false, isPopoverShown: false, pressesNow: 1, pressesWhenPopoverClosed: nil) == .openPopover)
  }
}
