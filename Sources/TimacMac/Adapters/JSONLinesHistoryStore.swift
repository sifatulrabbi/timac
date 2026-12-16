import Foundation
import TimacCore

@MainActor
final class JSONLinesHistoryStore: HistoryStore {
  private static let newline = UInt8(ascii: "\n")
  let file: URL

  init(file: URL) {
    self.file = file
  }

  func append(_ entry: TimeEntry) {
    do {
      var line = try TimacJSON.encoder(prettyPrinted: false).encode(entry)
      line.append(Self.newline)
      try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else {
        try line.write(to: file, options: .atomic)
        return
      }
      let handle = try FileHandle(forUpdating: file)
      defer { try? handle.close() }
      let size = try handle.seekToEnd()
      if size > 0 {
        try handle.seek(toOffset: size - 1)
        if try handle.read(upToCount: 1)?.first != Self.newline {
          line.insert(Self.newline, at: line.startIndex)
        }
        try handle.seekToEnd()
      }
      try handle.write(contentsOf: line)
    } catch {
      storageLog.error("Appending to \(self.file.path(percentEncoded: false), privacy: .public) failed: \(error, privacy: .public)")
    }
  }

  func entries(endingIn interval: DateInterval) -> [TimeEntry] {
    guard let data = try? Data(contentsOf: file) else { return [] }
    let decoder = TimacJSON.decoder()
    var seen = Set<String>()
    return data.split(separator: Self.newline)
      .compactMap { try? decoder.decode(TimeEntry.self, from: Data($0)) }
      .filter { seen.insert($0.id).inserted }
      .filter { interval.start <= $0.end && $0.end < interval.end }
  }
}
