import Foundation
import Testing
@testable import StintMac

struct StintURLCommandTests {
  func parse(_ string: String) -> StintURLCommand? {
    StintURLCommand(url: URL(string: string)!)
  }

  @Test func timerWithDurationAndName() {
    #expect(parse("stint://timer?duration=10m&name=Tea") == .timer(duration: 600, name: "Tea"))
  }

  @Test func timerAcceptsEveryDurationFormTheQuickEntryAccepts() {
    #expect(parse("stint://timer?duration=90s") == .timer(duration: 90, name: nil))
    #expect(parse("stint://timer?duration=25") == .timer(duration: 1500, name: nil))
    #expect(parse("stint://timer?duration=1:30:00") == .timer(duration: 5400, name: nil))
    #expect(parse("stint://timer?duration=1h%2030m") == .timer(duration: 5400, name: nil))
  }

  @Test func timerNameIsPercentDecoded() {
    #expect(parse("stint://timer?duration=5m&name=Green%20Tea") == .timer(duration: 300, name: "Green Tea"))
  }

  @Test func timerWithoutAValidDurationIsRejected() {
    #expect(parse("stint://timer") == nil)
    #expect(parse("stint://timer?duration=") == nil)
    #expect(parse("stint://timer?duration=soon") == nil)
    #expect(parse("stint://timer?duration=0") == nil)
  }

  @Test func focusBlockWithDuration() {
    #expect(parse("stint://focus?duration=2h") == .focusBlock(duration: 7200, name: nil))
    #expect(parse("stint://focus?duration=3h&name=Writing") == .focusBlock(duration: 10800, name: "Writing"))
  }

  @Test func routineByName() {
    #expect(parse("stint://routine?name=Deep%20Work%20Day") == .routine(name: "Deep Work Day"))
    #expect(parse("stint://routine") == nil)
    #expect(parse("stint://routine?name=") == nil)
  }

  @Test(arguments: [
    ("stint://stopwatch", StintURLCommand.stopwatch),
    ("stint://pomodoro", .pomodoro),
    ("stint://pause", .pause),
    ("stint://resume", .resume),
    ("stint://toggle", .toggle),
    ("stint://skip", .skip),
    ("stint://stop", .stop),
    ("stint://lap", .lap),
  ])
  func commandsWithoutArguments(url: String, command: StintURLCommand) {
    #expect(parse(url) == command)
  }

  @Test func commandNamesAreCaseInsensitiveAndToleratePathForm() {
    #expect(parse("stint://Pause") == .pause)
    #expect(parse("stint:pause") == .pause)
    #expect(parse("stint:///pause") == .pause)
  }

  @Test func otherSchemesAndUnknownCommandsAreRejected() {
    #expect(parse("https://timer?duration=10m") == nil)
    #expect(parse("stint://explode") == nil)
    #expect(parse("stint://") == nil)
  }

  @Test func urlRejectsADurationTooLargeToDisplay() {
    #expect(parse("stint://timer?duration=99999999999999999999") == nil)
    #expect(parse("stint://focus?duration=1000d") == nil)
  }

  @MainActor
  @Test func aHugeTimerFromAURLIsRefusedAndTheMenuBarStillRenders() {
    let directory = TemporaryDirectory()
    let controller = AppComposition.makeController(dataDirectory: directory.url, bundleIdentifier: nil)

    StintURLCommand.timer(duration: 6e21, name: nil).perform(on: controller)

    #expect(controller.snapshot == nil)
    #expect(!FileManager.default.fileExists(atPath: directory.file("session.json").path(percentEncoded: false)))
    _ = controller.menuBar
  }
}
