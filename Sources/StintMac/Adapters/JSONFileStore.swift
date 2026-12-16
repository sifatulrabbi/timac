import Foundation
import StintCore

@MainActor
final class JSONFileStore<Value: Codable>: ValueStore {
  typealias Decode = (JSONDecoder, Data) throws -> (value: Value, isComplete: Bool)

  let file: URL
  private let decode: Decode
  private let now: () -> Date
  private let report: (DataFileIssue) -> Void
  private var keepsOriginalBeforeNextSave = false

  convenience init(file: URL, now: @escaping () -> Date = Date.init, report: @escaping (DataFileIssue) -> Void = { _ in }) {
    self.init(file: file, now: now, report: report) { decoder, data in
      (try decoder.decode(Value.self, from: data), true)
    }
  }

  init(
    file: URL,
    now: @escaping () -> Date = Date.init,
    report: @escaping (DataFileIssue) -> Void = { _ in },
    decode: @escaping Decode
  ) {
    self.file = file
    self.now = now
    self.report = report
    self.decode = decode
  }

  static func list<Element: Codable>(
    file: URL,
    now: @escaping () -> Date = Date.init,
    report: @escaping (DataFileIssue) -> Void = { _ in }
  ) -> JSONFileStore<[Element]>
  where Value == [Element] {
    JSONFileStore(file: file, now: now, report: report) { decoder, data in
      let list = try decoder.decode(SkippingUndecodableElements<Element>.self, from: data)
      return (list.elements, list.skipped == 0)
    }
  }

  func load() -> Stored<Value> {
    let data: Data
    do {
      data = try Data(contentsOf: file)
    } catch CocoaError.fileReadNoSuchFile {
      return .missing
    } catch {
      storageLog.error("Reading \(self.path, privacy: .public) failed: \(error, privacy: .public)")
      report(DataFileIssue(file: file.lastPathComponent, kind: .cannotOpen))
      return .unreadable
    }
    do {
      let decoded = try decode(StintJSON.decoder(), data)
      if !decoded.isComplete {
        storageLog.error("\(self.path, privacy: .public) has entries this version cannot read; they are skipped")
        keepsOriginalBeforeNextSave = true
        report(DataFileIssue(file: file.lastPathComponent, kind: .partlyRead))
      }
      return .found(decoded.value)
    } catch {
      storageLog.error("\(self.path, privacy: .public) is corrupt: \(error, privacy: .public)")
      setAside(as: "corrupt", copying: false)
      return .unreadable
    }
  }

  func save(_ value: Value?) {
    preserveOriginalBeforeReplacing()
    do {
      guard let value else {
        try? FileManager.default.removeItem(at: file)
        return
      }
      try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try StintJSON.encoder(prettyPrinted: true).encode(value).write(to: file, options: .atomic)
    } catch {
      storageLog.error("Writing \(self.path, privacy: .public) failed: \(error, privacy: .public)")
    }
  }

  private var path: String { file.path(percentEncoded: false) }

  private func preserveOriginalBeforeReplacing() {
    let fileManager = FileManager.default
    if fileManager.fileExists(atPath: path), !fileManager.isReadableFile(atPath: path) {
      setAside(as: "unreadable", copying: false)
    } else if keepsOriginalBeforeNextSave {
      setAside(as: "partial", copying: true)
    }
    keepsOriginalBeforeNextSave = false
  }

  private func setAside(as reason: String, copying: Bool) {
    let stamp = now().formatted(Self.stampStyle)
    let base = "\(file.lastPathComponent).\(reason)-\(stamp)"
    var name = base
    var attempt = 1
    while FileManager.default.fileExists(atPath: Self.sibling(name, of: file).path(percentEncoded: false)) {
      attempt += 1
      name = "\(base)-\(attempt)"
    }
    let destination = Self.sibling(name, of: file)
    do {
      if copying {
        try FileManager.default.copyItem(at: file, to: destination)
      } else {
        try FileManager.default.moveItem(at: file, to: destination)
      }
      storageLog.error("Kept \(self.path, privacy: .public) as \(destination.lastPathComponent, privacy: .public)")
      report(DataFileIssue(file: file.lastPathComponent, kind: .setAside(keptAs: destination.lastPathComponent)))
    } catch {
      storageLog.error("Setting \(self.path, privacy: .public) aside failed: \(error, privacy: .public)")
    }
  }

  private static func sibling(_ name: String, of file: URL) -> URL {
    file.deletingLastPathComponent().appending(path: name, directoryHint: .notDirectory)
  }

  private static var stampStyle: Date.VerbatimFormatStyle {
    Date.VerbatimFormatStyle(
      format: "\(year: .defaultDigits)\(month: .twoDigits)\(day: .twoDigits)T\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)Z",
      timeZone: .gmt, calendar: Calendar(identifier: .gregorian))
  }
}

struct SkippingUndecodableElements<Element: Decodable>: Decodable {
  private struct Skipped: Decodable {
    init(from decoder: any Decoder) {}
  }

  let elements: [Element]
  let skipped: Int

  init(from decoder: any Decoder) throws {
    var container = try decoder.unkeyedContainer()
    var elements: [Element] = []
    var skipped = 0
    while !container.isAtEnd {
      if let element = try? container.decode(Element.self) {
        elements.append(element)
      } else {
        _ = try container.decode(Skipped.self)
        skipped += 1
      }
    }
    self.elements = elements
    self.skipped = skipped
  }
}
