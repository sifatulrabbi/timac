import Foundation
import TimacCore
import Testing
@testable import TimacMac

@MainActor
struct OnDiskFormatTests {
  let directory = TemporaryDirectory()

  func instant(_ text: String) throws -> Date {
    try Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(text)
  }

  func normalized(_ data: Data) throws -> String {
    let object = try JSONSerialization.jsonObject(with: data)
    return String(decoding: try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
  }

  func decodeAndReencode<Value: Codable>(_ type: Value.Type, _ fixture: String) throws -> Value {
    let value = try TimacJSON.decoder().decode(Value.self, from: Data(fixture.utf8))
    let reencoded = try TimacJSON.encoder(prettyPrinted: false).encode(value)
    #expect(try normalized(reencoded) == normalized(Data(fixture.utf8)))
    return value
  }

  @Test func stopwatchSession() throws {
    let fixture = #"""
      {
        "id": "0D4F5E6A-1111-4C3B-9A5E-000000000001",
        "isFinished": false,
        "lastAdvancedAt": "2027-01-15T08:01:30.000Z",
        "stopwatch": {
          "laps": [30],
          "run": {
            "closedIntervals": [{"end": "2027-01-15T08:00:45.000Z", "start": "2027-01-15T08:00:00.000Z"}],
            "runningSince": "2027-01-15T08:01:00.000Z",
            "startedAt": "2027-01-15T08:00:00.000Z"
          }
        }
      }
      """#

    let session = try decodeAndReencode(Session.self, fixture)
    let snapshot = session.snapshot(at: try instant("2027-01-15T08:02:00.000Z"))

    #expect(session.id == UUID(uuidString: "0D4F5E6A-1111-4C3B-9A5E-000000000001"))
    #expect(snapshot.status == .running)
    #expect(snapshot.elapsed == 105)
    #expect(snapshot.mode == .stopwatch(laps: [Lap(number: 1, split: 30, total: 30)]))
  }

  static let deepWork = #"""
    {
      "autoAdvance": true,
      "blocks": [
        {"duration": 3000, "id": "0D4F5E6A-2222-4C3B-9A5E-000000000001", "kind": "focus", "name": "Write"},
        {"duration": 600, "id": "0D4F5E6A-2222-4C3B-9A5E-000000000002", "kind": "rest", "name": "Walk"}
      ],
      "id": "0D4F5E6A-2222-4C3B-9A5E-000000000000",
      "name": "Deep Work",
      "repetition": {"times": 2}
    }
    """#

  func routineSession(run: String?, addedTime: Int = 120) -> String {
    let runField = run.map { #", "run": \#($0)"# } ?? ""
    return #"""
      {
        "id": "0D4F5E6A-1111-4C3B-9A5E-000000000002",
        "isFinished": false,
        "lastAdvancedAt": "2027-01-15T08:52:00.000Z",
        "sequence": {
          "addedTime": \#(addedTime),
          "blockIndex": 1,
          "cycleIndex": 0,
          "routine": \#(Self.deepWork)\#(runField)
        }
      }
      """#
  }

  @Test func runningRoutineSession() throws {
    let fixture = routineSession(run: #"""
      {"closedIntervals": [], "runningSince": "2027-01-15T08:50:00.000Z", "startedAt": "2027-01-15T08:50:00.000Z"}
      """#)

    let session = try decodeAndReencode(Session.self, fixture)
    let snapshot = session.snapshot(at: try instant("2027-01-15T08:55:00.000Z"))

    #expect(snapshot.status == .running)
    #expect(snapshot.countdown?.block.name == "Walk")
    #expect(snapshot.countdown?.remaining == 420)
    #expect(snapshot.countdown?.position == RoutinePosition(blockIndex: 1, blockCount: 2, cycleIndex: 0, cycleCount: 2))
    #expect(snapshot.countdown?.endsAt == (try instant("2027-01-15T09:02:00.000Z")))
  }

  @Test func pausedRoutineSession() throws {
    let fixture = routineSession(run: #"""
      {
        "closedIntervals": [{"end": "2027-01-15T08:52:00.000Z", "start": "2027-01-15T08:50:00.000Z"}],
        "startedAt": "2027-01-15T08:50:00.000Z"
      }
      """#)

    let session = try decodeAndReencode(Session.self, fixture)
    let snapshot = session.snapshot(at: try instant("2027-01-15T10:00:00.000Z"))

    #expect(snapshot.status == .paused)
    #expect(snapshot.countdown?.remaining == 600)
  }

  @Test func routineSessionAwaitingTheUser() throws {
    let session = try decodeAndReencode(Session.self, routineSession(run: nil, addedTime: 0))
    let snapshot = session.snapshot(at: try instant("2027-01-15T10:00:00.000Z"))

    #expect(snapshot.status == .awaitingUser)
    #expect(snapshot.countdown?.block.name == "Walk")
    #expect(snapshot.countdown?.remaining == 600)
  }

  @Test func routineList() throws {
    let fixture = #"""
      [
        \#(Self.deepWork),
        {
          "autoAdvance": false,
          "blocks": [{"duration": 1500, "id": "0D4F5E6A-3333-4C3B-9A5E-000000000001", "kind": "timer", "name": "Tea"}],
          "id": "0D4F5E6A-3333-4C3B-9A5E-000000000000",
          "name": "Once",
          "repetition": "once"
        },
        {
          "autoAdvance": true,
          "blocks": [{"duration": 60, "id": "0D4F5E6A-4444-4C3B-9A5E-000000000001", "kind": "focus", "name": "Sprint"}],
          "id": "0D4F5E6A-4444-4C3B-9A5E-000000000000",
          "name": "Forever",
          "repetition": "forever"
        }
      ]
      """#

    let routines = try decodeAndReencode([Routine].self, fixture)

    #expect(routines.map(\.name) == ["Deep Work", "Once", "Forever"])
    #expect(routines.map(\.repetition) == [.times(2), .once, .forever])
    #expect(routines.map(\.autoAdvance) == [true, false, true])
    #expect(routines[0].blocks.map(\.kind) == [.focus, .rest])
    #expect(routines[0].blocks.map(\.duration) == [3_000, 600])
    #expect(routines[0].blocks[1].id == UUID(uuidString: "0D4F5E6A-2222-4C3B-9A5E-000000000002"))
    #expect(routines[1].blocks.map(\.kind) == [.timer])
  }

  @Test func settings() throws {
    let fixture = #"""
      {
        "focusMusic": {"playsDuringFocus": true},
        "menuBar": {"showsBlockName": true, "showsSeconds": false},
        "pomodoro": {"focus": 3000, "longBreak": 1200, "roundsBeforeLongBreak": 3, "shortBreak": 420}
      }
      """#

    let settings = try decodeAndReencode(Settings.self, fixture)

    #expect(settings == Settings(
      menuBar: MenuBarSettings(showsSeconds: false, showsBlockName: true),
      pomodoro: PomodoroConfig(focus: 3_000, shortBreak: 420, longBreak: 1_200, roundsBeforeLongBreak: 3)))
  }

  @Test func settingsWithFocusMusic() throws {
    let fixture = #"""
      {
        "focusMusic": {"playsDuringFocus": false, "track": "file:///Users/someone/Music/lofi%20mix.m4a"},
        "menuBar": {"showsBlockName": false, "showsSeconds": true},
        "pomodoro": {"focus": 1500, "longBreak": 900, "roundsBeforeLongBreak": 4, "shortBreak": 300}
      }
      """#

    let settings = try decodeAndReencode(Settings.self, fixture)

    #expect(settings.focusMusic == FocusMusicSettings(
      track: URL(filePath: "/Users/someone/Music/lofi mix.m4a"), playsDuringFocus: false))
  }

  @Test func settingsWrittenBeforeFocusMusicPlayDuringFocusOnceATrackIsChosen() throws {
    let settings = try TimacJSON.decoder().decode(Settings.self, from: Data(#"{"menuBar": {}}"#.utf8))

    #expect(settings.focusMusic == FocusMusicSettings(track: nil, playsDuringFocus: true))
  }

  @Test func routineHistoryLine() throws {
    let fixture = #"""
      {"activeDuration":3000,"activeIntervals":[{"end":"2027-01-15T08:20:00.000Z","start":"2027-01-15T08:00:00.000Z"},{"end":"2027-01-15T09:00:00.000Z","start":"2027-01-15T08:30:00.000Z"}],"blockID":"0D4F5E6A-2222-4C3B-9A5E-000000000001","blockIndex":0,"blockName":"Write","cycleIndex":1,"end":"2027-01-15T09:00:00.000Z","id":"0D4F5E6A-1111-4C3B-9A5E-000000000002-1-0","kind":"focus","outcome":"completed","plannedDuration":3000,"routineID":"0D4F5E6A-2222-4C3B-9A5E-000000000000","routineName":"Deep Work","schema":1,"sessionID":"0D4F5E6A-1111-4C3B-9A5E-000000000002","start":"2027-01-15T08:00:00.000Z","utcOffsetSeconds":3600}
      """#

    let entry = try decodeAndReencode(TimeEntry.self, fixture)

    #expect(entry.id == "0D4F5E6A-1111-4C3B-9A5E-000000000002-1-0")
    #expect(entry.schemaVersion == 1)
    #expect(entry.sessionID == UUID(uuidString: "0D4F5E6A-1111-4C3B-9A5E-000000000002"))
    #expect(entry.routineID == UUID(uuidString: "0D4F5E6A-2222-4C3B-9A5E-000000000000"))
    #expect(entry.blockID == UUID(uuidString: "0D4F5E6A-2222-4C3B-9A5E-000000000001"))
    #expect(entry.routineName == "Deep Work")
    #expect(entry.blockName == "Write")
    #expect(entry.blockIndex == 0)
    #expect(entry.cycleIndex == 1)
    #expect(entry.kind == .focus)
    #expect(entry.plannedDuration == 3_000)
    #expect(entry.start == (try instant("2027-01-15T08:00:00.000Z")))
    #expect(entry.end == (try instant("2027-01-15T09:00:00.000Z")))
    #expect(entry.activeIntervals.count == 2)
    #expect(entry.activeDuration == 3_000)
    #expect(entry.utcOffsetSeconds == 3_600)
    #expect(entry.outcome == .completed)
  }

  @Test func stopwatchHistoryLine() throws {
    let fixture = #"""
      {"activeDuration":90,"activeIntervals":[{"end":"2027-01-15T08:01:30.000Z","start":"2027-01-15T08:00:00.000Z"}],"blockIndex":0,"blockName":"Stopwatch","cycleIndex":0,"end":"2027-01-15T08:01:30.000Z","id":"0D4F5E6A-1111-4C3B-9A5E-000000000001-0-0","kind":"stopwatch","outcome":"stopped","schema":1,"sessionID":"0D4F5E6A-1111-4C3B-9A5E-000000000001","start":"2027-01-15T08:00:00.000Z","utcOffsetSeconds":-18000}
      """#

    let entry = try decodeAndReencode(TimeEntry.self, fixture)

    #expect(entry.kind == .stopwatch)
    #expect(entry.routineID == nil)
    #expect(entry.blockID == nil)
    #expect(entry.plannedDuration == nil)
    #expect(entry.activeDuration == 90)
    #expect(entry.utcOffsetSeconds == -18_000)
  }

  @Test func relaunchWithAPersistedHugeTimerDoesNotCrash() throws {
    try FileManager.default.createDirectory(at: directory.url, withIntermediateDirectories: true)
    let huge = routineSession(run: nil, addedTime: 0)
      .replacingOccurrences(of: #""duration": 600"#, with: #""duration": 6e21"#)
    try Data(huge.utf8).write(to: directory.file("session.json"))

    let relaunched = AppComposition.makeController(dataDirectory: directory.url, bundleIdentifier: nil)

    #expect(relaunched.snapshot == nil)
    _ = relaunched.menuBar
    #expect(!FileManager.default.fileExists(atPath: directory.file("session.json").path(percentEncoded: false)))
  }

  @Test(arguments: [#""blockIndex": 7"#, #""cycleIndex": 2"#, #""cycleIndex": -1"#])
  func relaunchWithASessionPositionedOutsideItsRoutineDoesNotCrash(position: String) throws {
    try FileManager.default.createDirectory(at: directory.url, withIntermediateDirectories: true)
    let key = position.hasPrefix(#""blockIndex""#) ? #""blockIndex": 1"# : #""cycleIndex": 0"#
    let edited = routineSession(run: nil).replacingOccurrences(of: key, with: position)
    try Data(edited.utf8).write(to: directory.file("session.json"))

    let relaunched = AppComposition.makeController(dataDirectory: directory.url, bundleIdentifier: nil)

    #expect(relaunched.snapshot == nil)
    _ = relaunched.menuBar
  }
}
