import Foundation
import TimacCore
import Testing
@testable import TimacMac

@MainActor
struct JSONFileStoreTests {
  let directory = TemporaryDirectory()
  let incident = Date(timeIntervalSince1970: 1_800_000_000)

  func setAsideFiles(named name: String) throws -> [URL] {
    try FileManager.default.contentsOfDirectory(at: directory.url, includingPropertiesForKeys: nil)
      .filter { $0.lastPathComponent.hasPrefix("\(name).") }
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
  }

  func makeDirectory() throws {
    try FileManager.default.createDirectory(at: directory.url, withIntermediateDirectories: true)
  }

  func setPermissions(_ permissions: Int, of file: URL) throws {
    try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: file.path(percentEncoded: false))
  }

  @Test func missingFileLoadsAsMissing() {
    let store = JSONFileStore<Settings>(file: directory.file("settings.json"))
    #expect(store.load() == .missing)
  }

  @Test func savedValueRoundTripsAndCreatesTheDirectory() {
    let file = directory.file("routines.json")
    let routines = [Routine.deepWorkDay(), .pomodoro(.standard)]
    JSONFileStore<[Routine]>.list(file: file).save(routines)
    #expect(JSONFileStore<[Routine]>.list(file: file).load() == .found(routines))
  }

  @Test func sessionRoundTripsWithItsAnchors() throws {
    let file = directory.file("session.json")
    let startedAt = Date(timeIntervalSinceReferenceDate: 800_000_000.123)
    var session = Session.start(.routine(.timer(duration: 600, name: "Tea")), at: startedAt)!
    _ = session.pause(at: startedAt + 42.5)
    JSONFileStore<Session>(file: file).save(session)
    let restored = try #require(JSONFileStore<Session>(file: file).load().value).snapshot(at: startedAt + 100)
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
    #expect(store.load() == .missing)
  }

  @Test func savingNilWhenNothingIsStoredIsHarmless() {
    let store = JSONFileStore<Settings>(file: directory.file("session.json"))
    store.save(nil)
    #expect(store.load() == .missing)
  }

  @Test func corruptFileLoadsAsUnreadableAndIsSetAsideUnderATimestampedName() throws {
    let file = directory.file("routines.json")
    try makeDirectory()
    try Data("{ not json".utf8).write(to: file)

    let store = JSONFileStore<[Routine]>.list(file: file, now: { incident })
    #expect(store.load() == .unreadable)

    let setAside = try setAsideFiles(named: "routines.json")
    #expect(setAside.map(\.lastPathComponent) == ["routines.json.corrupt-20270115T080000Z"])
    store.save([])
    #expect(try Data(contentsOf: setAside[0]) == Data("{ not json".utf8))
  }

  @Test func aSecondCorruptionDoesNotDestroyTheFirstSetAsideCopy() throws {
    let file = directory.file("routines.json")
    try makeDirectory()
    let store = JSONFileStore<[Routine]>.list(file: file, now: { incident })
    try Data("{ my real routines, damaged".utf8).write(to: file)
    _ = store.load()
    try Data("{ second damage".utf8).write(to: file)
    _ = store.load()

    let contents = try setAsideFiles(named: "routines.json").map { try String(contentsOf: $0, encoding: .utf8) }
    #expect(contents.count == 2)
    #expect(contents.contains { $0.contains("my real routines") })
    #expect(contents.contains { $0.contains("second damage") })
  }

  @Test func unreadableFileLoadsAsUnreadableAndStaysInPlace() throws {
    let file = directory.file("routines.json")
    try makeDirectory()
    let mine = [Routine(name: "My Morning", blocks: [Block(name: "Write", kind: .focus, duration: 3600)])]
    JSONFileStore<[Routine]>.list(file: file).save(mine)
    try setPermissions(0o000, of: file)
    defer { try? setPermissions(0o644, of: file) }

    #expect(JSONFileStore<[Routine]>.list(file: file).load() == .unreadable)

    try setPermissions(0o644, of: file)
    #expect(JSONFileStore<[Routine]>.list(file: file).load() == .found(mine))
  }

  @Test func unreadableRoutinesFileSurvivesLaunch() throws {
    let file = directory.file("routines.json")
    try makeDirectory()
    let mine = [Routine(name: "My Morning", blocks: [Block(name: "Write", kind: .focus, duration: 3600)])]
    JSONFileStore<[Routine]>.list(file: file).save(mine)
    try setPermissions(0o000, of: file)
    defer { try? setPermissions(0o644, of: file) }

    _ = AppComposition.makeController(dataDirectory: directory.url, bundleIdentifier: nil)

    try setPermissions(0o644, of: file)
    #expect(JSONFileStore<[Routine]>.list(file: file).load().value?.map(\.name) == ["My Morning"])
  }

  @Test func savingOverAnUnreadableFileSetsItAsideFirst() throws {
    let file = directory.file("settings.json")
    try makeDirectory()
    let store = JSONFileStore<Settings>(file: file, now: { incident })
    store.save(Settings(menuBar: MenuBarSettings(showsSeconds: false)))
    try setPermissions(0o000, of: file)

    store.save(Settings())

    #expect(store.load() == .found(Settings()))
    let setAside = try #require(try setAsideFiles(named: "settings.json").first)
    #expect(setAside.lastPathComponent == "settings.json.unreadable-20270115T080000Z")
    try setPermissions(0o644, of: setAside)
    #expect(JSONFileStore<Settings>(file: setAside).load() == .found(Settings(menuBar: MenuBarSettings(showsSeconds: false))))
  }

  @Test func oneRoutineWithAnUnknownBlockKindDoesNotLoseTheOthers() throws {
    let file = directory.file("routines.json")
    let store = JSONFileStore<[Routine]>.list(file: file, now: { incident })
    let good = Routine(name: "Good", blocks: [Block(name: "A", kind: .focus, duration: 60)])
    let fromANewerBuild = Routine(name: "Newer", blocks: [Block(name: "B", kind: .focus, duration: 60)])
    store.save([fromANewerBuild, good])
    var json = try String(contentsOf: file, encoding: .utf8)
    json = json.replacingOccurrences(of: #""kind" : "focus""#, with: #""kind" : "meeting""#, range: json.range(of: #""kind" : "focus""#))
    try Data(json.utf8).write(to: file)

    #expect(store.load() == .found([good]))
  }

  @Test func aRoutineWithAnUnknownRepetitionIsSkipped() throws {
    let file = directory.file("routines.json")
    try makeDirectory()
    let json = #"""
      [
        {"autoAdvance": true, "blocks": [], "id": "6F1C1A52-5A35-4C08-9D3A-0D1B2B7C9E01", "name": "Newer", "repetition": {"weekdays": [1, 3]}},
        {"autoAdvance": true, "blocks": [], "id": "6F1C1A52-5A35-4C08-9D3A-0D1B2B7C9E02", "name": "Kept", "repetition": "once"}
      ]
      """#
    try Data(json.utf8).write(to: file)

    #expect(JSONFileStore<[Routine]>.list(file: file).load().value?.map(\.name) == ["Kept"])
  }

  @Test func savingAfterSkippingRoutinesKeepsACopyOfTheOriginalFile() throws {
    let file = directory.file("routines.json")
    try makeDirectory()
    let original = #"[{"autoAdvance": true, "blocks": [], "id": "6F1C1A52-5A35-4C08-9D3A-0D1B2B7C9E01", "name": "Newer", "repetition": {"weekdays": [1]}}]"#
    try Data(original.utf8).write(to: file)
    let store = JSONFileStore<[Routine]>.list(file: file, now: { incident })

    #expect(store.load() == .found([]))
    store.save([Routine.deepWorkDay()])
    store.save([Routine.deepWorkDay(), .pomodoro(.standard)])

    let setAside = try setAsideFiles(named: "routines.json")
    #expect(setAside.map(\.lastPathComponent) == ["routines.json.partial-20270115T080000Z"])
    #expect(try String(contentsOf: setAside[0], encoding: .utf8) == original)
  }

  @Test func savedFileIsReadableJSONWithISODates() throws {
    let file = directory.file("session.json")
    let session = Session.start(.stopwatch, at: Date(timeIntervalSince1970: 1_800_000_000.25))!
    JSONFileStore<Session>(file: file).save(session)
    let text = try String(contentsOf: file, encoding: .utf8)
    #expect(text.contains("2027-01-15T08:00:00.250Z"))
  }
}
