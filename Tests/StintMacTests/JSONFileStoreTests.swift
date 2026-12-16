import Foundation
import StintCore
import Testing
@testable import StintMac

@MainActor
struct JSONFileStoreTests {
  let directory = TemporaryDirectory()

  @Test func missingFileLoadsAsNil() {
    let store = JSONFileStore<Settings>(file: directory.file("settings.json"))
    #expect(store.load() == nil)
  }

  @Test func savedValueRoundTripsAndCreatesTheDirectory() {
    let file = directory.file("routines.json")
    let routines = [Routine.deepWorkDay(), .pomodoro(.standard)]
    JSONFileStore<[Routine]>(file: file).save(routines)
    #expect(JSONFileStore<[Routine]>(file: file).load() == routines)
  }

  @Test func sessionRoundTripsWithItsAnchors() throws {
    let file = directory.file("session.json")
    let startedAt = Date(timeIntervalSinceReferenceDate: 800_000_000.123)
    var session = Session.start(.routine(.timer(duration: 600, name: "Tea")), at: startedAt)!
    _ = session.pause(at: startedAt + 42.5)
    JSONFileStore<Session>(file: file).save(session)
    let restored = try #require(JSONFileStore<Session>(file: file).load()).snapshot(at: startedAt + 100)
    let original = session.snapshot(at: startedAt + 100)
    #expect(restored.status == .paused)
    #expect(restored.clock == original.clock)
    #expect(abs(restored.elapsed - original.elapsed) < 0.001)
  }

  @Test func savingNilDeletesTheFile() {
    let file = directory.file("session.json")
    let store = JSONFileStore<Settings>(file: file)
    store.save(Settings())
    store.save(nil)
    #expect(!FileManager.default.fileExists(atPath: file.path(percentEncoded: false)))
    #expect(store.load() == nil)
  }

  @Test func savingNilWhenNothingIsStoredIsHarmless() {
    let store = JSONFileStore<Settings>(file: directory.file("session.json"))
    store.save(nil)
    #expect(store.load() == nil)
  }

  @Test func corruptFileLoadsAsNilAndIsSetAsideRatherThanLost() throws {
    let file = directory.file("routines.json")
    try FileManager.default.createDirectory(at: directory.url, withIntermediateDirectories: true)
    try Data("{ not json".utf8).write(to: file)

    let store = JSONFileStore<[Routine]>(file: file)
    #expect(store.load() == nil)

    let setAside = directory.file("routines.json.corrupt")
    #expect(try Data(contentsOf: setAside) == Data("{ not json".utf8))
    store.save([])
    #expect(try Data(contentsOf: setAside) == Data("{ not json".utf8))
  }

  @Test func savedFileIsReadableJSONWithISODates() throws {
    let file = directory.file("session.json")
    let session = Session.start(.stopwatch, at: Date(timeIntervalSince1970: 1_800_000_000.25))!
    JSONFileStore<Session>(file: file).save(session)
    let text = try String(contentsOf: file, encoding: .utf8)
    #expect(text.contains("2027-01-15T08:00:00.250Z"))
  }
}
