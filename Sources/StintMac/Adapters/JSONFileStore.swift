import Foundation
import StintCore

@MainActor
final class JSONFileStore<Value: Codable>: ValueStore {
  let file: URL

  init(file: URL) {
    self.file = file
  }

  func load() -> Value? {
    let data: Data
    do {
      data = try Data(contentsOf: file)
    } catch CocoaError.fileReadNoSuchFile {
      return nil
    } catch {
      storageLog.error("Reading \(self.file.path(percentEncoded: false), privacy: .public) failed: \(error, privacy: .public)")
      return nil
    }
    do {
      return try StintJSON.decoder().decode(Value.self, from: data)
    } catch {
      storageLog.error("\(self.file.path(percentEncoded: false), privacy: .public) is corrupt: \(error, privacy: .public)")
      setAsideCorruptFile()
      return nil
    }
  }

  func save(_ value: Value?) {
    do {
      guard let value else {
        try? FileManager.default.removeItem(at: file)
        return
      }
      try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try StintJSON.encoder(prettyPrinted: true).encode(value).write(to: file, options: .atomic)
    } catch {
      storageLog.error("Writing \(self.file.path(percentEncoded: false), privacy: .public) failed: \(error, privacy: .public)")
    }
  }

  private func setAsideCorruptFile() {
    let destination = file.appendingPathExtension("corrupt")
    try? FileManager.default.removeItem(at: destination)
    try? FileManager.default.moveItem(at: file, to: destination)
  }
}
