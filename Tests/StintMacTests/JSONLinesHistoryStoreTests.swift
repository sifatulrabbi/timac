import Foundation
import StintCore
import Testing
@testable import StintMac

@MainActor
struct JSONLinesHistoryStoreTests {
  let directory = TemporaryDirectory()
  let t0 = Date(timeIntervalSince1970: 1_800_000_000)

  func entry(_ name: String, endingAt end: Date, kind: EntryKind = .focus) -> TimeEntry {
    TimeEntry(
      BlockRun(
        sessionID: UUID(), routineID: UUID(), routineName: "Deep Work Day", blockID: UUID(), blockName: name,
        kind: kind, plannedDuration: 60, start: end - 60, end: end,
        activeIntervals: [DateInterval(start: end - 60, end: end)], outcome: .completed),
      utcOffsetSeconds: 3_600)
  }

  @Test func theSameEntryAppendedTwiceIsReadOnce() {
    let history = JSONLinesHistoryStore(file: directory.file("history.jsonl"))
    let once = entry("Once", endingAt: t0)
    var replayed = once
    replayed.utcOffsetSeconds = 0
    history.append(once)
    history.append(entry("Other", endingAt: t0 + 1))
    history.append(replayed)

    let found = history.entries(endingIn: DateInterval(start: t0 - 10, end: t0 + 10))
    #expect(found.map(\.blockName) == ["Once", "Other"])
    #expect(found.first == once)
  }

  @Test func missingFileHasNoEntries() {
    let history = JSONLinesHistoryStore(file: directory.file("history.jsonl"))
    #expect(history.entries(endingIn: DateInterval(start: .distantPast, end: .distantFuture)).isEmpty)
  }

  @Test func appendedEntriesRoundTripInOrderAcrossInstances() {
    let file = directory.file("history.jsonl")
    let first = entry("One", endingAt: t0)
    let second = entry("Two", endingAt: t0 + 60, kind: .stopwatch)
    JSONLinesHistoryStore(file: file).append(first)
    JSONLinesHistoryStore(file: file).append(second)

    let all = JSONLinesHistoryStore(file: file).entries(endingIn: DateInterval(start: t0 - 3600, end: t0 + 3600))
    #expect(all == [first, second])
  }

  @Test func writesOneJSONObjectPerLine() throws {
    let file = directory.file("history.jsonl")
    let history = JSONLinesHistoryStore(file: file)
    history.append(entry("One", endingAt: t0))
    history.append(entry("Two", endingAt: t0 + 1))
    let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n")
    #expect(lines.count == 2)
    #expect(lines.allSatisfy { $0.hasPrefix("{") && $0.hasSuffix("}") })
  }

  @Test func rangeQueryIsHalfOpenOnTheEnd() {
    let history = JSONLinesHistoryStore(file: directory.file("history.jsonl"))
    let atStart = entry("AtStart", endingAt: t0)
    let inside = entry("Inside", endingAt: t0 + 30)
    let atEnd = entry("AtEnd", endingAt: t0 + 60)
    let before = entry("Before", endingAt: t0 - 1)
    for item in [before, atStart, inside, atEnd] { history.append(item) }

    let found = history.entries(endingIn: DateInterval(start: t0, end: t0 + 60))
    #expect(found.map(\.blockName) == ["AtStart", "Inside"])
  }

  @Test func corruptOrTruncatedLinesAreSkippedAndAppendingStillWorks() throws {
    let file = directory.file("history.jsonl")
    let history = JSONLinesHistoryStore(file: file)
    history.append(entry("Good", endingAt: t0))
    let handle = try FileHandle(forWritingTo: file)
    try handle.seekToEnd()
    try handle.write(contentsOf: Data("{\"blockName\":\"trunc".utf8))
    try handle.close()
    history.append(entry("AfterCrash", endingAt: t0 + 1))

    let found = history.entries(endingIn: DateInterval(start: t0 - 10, end: t0 + 10))
    #expect(found.map(\.blockName) == ["Good", "AfterCrash"])
  }
}
