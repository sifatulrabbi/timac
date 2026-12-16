import Foundation
import Testing
@testable import TimacMac

struct TimacURLCommandTests {
  func parse(_ string: String) -> TimacURLCommand? {
    TimacURLCommand(url: URL(string: string)!)
  }

  @Test func timerWithDurationAndName() {
    #expect(parse("timac://timer?duration=10m&name=Tea") == .timer(duration: 600, name: "Tea"))
  }

  @Test func timerAcceptsEveryDurationFormTheQuickEntryAccepts() {
    #expect(parse("timac://timer?duration=90s") == .timer(duration: 90, name: nil))
    #expect(parse("timac://timer?duration=25") == .timer(duration: 1500, name: nil))
    #expect(parse("timac://timer?duration=1:30:00") == .timer(duration: 5400, name: nil))
    #expect(parse("timac://timer?duration=1h%2030m") == .timer(duration: 5400, name: nil))
  }

  @Test func timerNameIsPercentDecoded() {
    #expect(parse("timac://timer?duration=5m&name=Green%20Tea") == .timer(duration: 300, name: "Green Tea"))
  }

  @Test func timerWithoutAValidDurationIsRejected() {
    #expect(parse("timac://timer") == nil)
    #expect(parse("timac://timer?duration=") == nil)
    #expect(parse("timac://timer?duration=soon") == nil)
    #expect(parse("timac://timer?duration=0") == nil)
  }

  @Test func focusBlockWithDuration() {
    #expect(parse("timac://focus?duration=2h") == .focusBlock(duration: 7200, name: nil))
    #expect(parse("timac://focus?duration=3h&name=Writing") == .focusBlock(duration: 10800, name: "Writing"))
  }

  @Test func routineByName() {
    #expect(parse("timac://routine?name=Deep%20Work%20Day") == .routine(name: "Deep Work Day"))
    #expect(parse("timac://routine") == nil)
    #expect(parse("timac://routine?name=") == nil)
  }

  @Test(arguments: [
    ("timac://stopwatch", TimacURLCommand.stopwatch),
    ("timac://pomodoro", .pomodoro),
    ("timac://pause", .pause),
    ("timac://resume", .resume),
    ("timac://toggle", .toggle),
    ("timac://skip", .skip),
    ("timac://stop", .stop),
    ("timac://lap", .lap),
  ])
  func commandsWithoutArguments(url: String, command: TimacURLCommand) {
    #expect(parse(url) == command)
  }

  @Test func commandNamesAreCaseInsensitiveAndToleratePathForm() {
    #expect(parse("timac://Pause") == .pause)
    #expect(parse("timac:pause") == .pause)
    #expect(parse("timac:///pause") == .pause)
  }

  @Test func otherSchemesAndUnknownCommandsAreRejected() {
    #expect(parse("https://timer?duration=10m") == nil)
    #expect(parse("timac://explode") == nil)
    #expect(parse("timac://") == nil)
  }

  @Test func urlRejectsADurationTooLargeToDisplay() {
    #expect(parse("timac://timer?duration=99999999999999999999") == nil)
    #expect(parse("timac://focus?duration=1000d") == nil)
  }

  @MainActor
  @Test func aHugeTimerFromAURLIsRefusedAndTheMenuBarStillRenders() {
    let directory = TemporaryDirectory()
    let controller = AppComposition.makeController(dataDirectory: directory.url, bundleIdentifier: nil)

    TimacURLCommand.timer(duration: 6e21, name: nil).perform(on: controller)

    #expect(controller.snapshot == nil)
    #expect(!FileManager.default.fileExists(atPath: directory.file("session.json").path(percentEncoded: false)))
    _ = controller.menuBar
  }
}
