import Foundation
import Testing
@testable import StintMac

@MainActor
struct AppCompositionTests {
  @Test func theControllersCalendarFollowsATimeZoneChange() {
    let original = NSTimeZone.default
    defer { NSTimeZone.default = original }
    NSTimeZone.default = TimeZone(identifier: "America/Los_Angeles")!
    let calendar = AppComposition.calendar
    NSTimeZone.default = TimeZone(identifier: "Asia/Tokyo")!

    #expect(calendar.timeZone.identifier == "Asia/Tokyo")
  }
}
