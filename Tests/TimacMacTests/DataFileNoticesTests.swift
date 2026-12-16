import Foundation
import TimacCore
import Testing
@testable import TimacMac

@MainActor
struct DataFileNoticesTests {
  let directory = TemporaryDirectory()
  let incident = Date(timeIntervalSince1970: 1_800_000_000)

  func store(_ name: String, into notices: DataFileNotices) -> JSONFileStore<[Routine]> {
    JSONFileStore<[Routine]>.list(file: directory.file(name), now: { incident }, report: notices.record)
  }

  func write(_ text: String, to name: String) throws {
    try FileManager.default.createDirectory(at: directory.url, withIntermediateDirectories: true)
    try Data(text.utf8).write(to: directory.file(name))
  }

  @Test func aCorruptFileIsReportedWithTheNameItWasKeptUnder() throws {
    let notices = DataFileNotices(directory: directory.url)
    try write("{ not json", to: "routines.json")

    _ = store("routines.json", into: notices).load()

    #expect(notices.issues == [DataFileIssue(file: "routines.json", kind: .setAside(keptAs: "routines.json.corrupt-20270115T080000Z"))])
    #expect(FileManager.default.fileExists(atPath: notices.location(of: notices.issues[0]).path(percentEncoded: false)))
  }

  @Test func aPartlyReadFileIsReportedAtLoadAndThenByItsCopyWhenSaved() throws {
    let notices = DataFileNotices(directory: directory.url)
    try write(#"[{"autoAdvance": true, "blocks": [], "id": "6F1C1A52-5A35-4C08-9D3A-0D1B2B7C9E01", "name": "Newer", "repetition": {"weekdays": [1]}}]"#, to: "routines.json")
    let store = store("routines.json", into: notices)

    _ = store.load()
    #expect(notices.issues == [DataFileIssue(file: "routines.json", kind: .partlyRead)])

    store.save([])
    #expect(notices.issues == [DataFileIssue(file: "routines.json", kind: .setAside(keptAs: "routines.json.partial-20270115T080000Z"))])
  }

  @Test func aFileThatCannotBeOpenedIsReportedAndLeftWhereItIs() throws {
    let notices = DataFileNotices(directory: directory.url)
    try write("[]", to: "routines.json")
    let path = directory.file("routines.json").path(percentEncoded: false)
    try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: path) }

    _ = store("routines.json", into: notices).load()

    #expect(notices.issues == [DataFileIssue(file: "routines.json", kind: .cannotOpen)])
    #expect(notices.location(of: notices.issues[0]) == directory.file("routines.json"))
  }

  @Test func aHealthyFileReportsNothingAndDismissingClearsTheNotice() throws {
    let notices = DataFileNotices(directory: directory.url)
    try write("[]", to: "routines.json")
    _ = store("routines.json", into: notices).load()
    #expect(notices.issues.isEmpty)

    notices.record(DataFileIssue(file: "settings.json", kind: .cannotOpen))
    notices.dismiss()
    #expect(notices.issues.isEmpty)
  }

  @Test func theNoticeSaysWhatHappenedInPlainWords() {
    #expect(DataFileIssue(file: "routines.json", kind: .setAside(keptAs: "routines.json.corrupt-1")).message
      == "routines.json could not be read, so Timac kept it as routines.json.corrupt-1 and carried on without it.")
    #expect(DataFileIssue(file: "routines.json", kind: .partlyRead).message
      == "Some of routines.json could not be read. Timac keeps a copy of the original before it next saves.")
    #expect(DataFileIssue(file: "settings.json", kind: .cannotOpen).message
      == "Timac could not open settings.json and left it as it is. Until it can, Timac uses its defaults.")
  }
}
