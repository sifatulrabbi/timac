import Foundation

final class TemporaryDirectory: Sendable {
  let url: URL

  init() {
    url = FileManager.default.temporaryDirectory
      .appending(path: "timac-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
  }

  func file(_ name: String) -> URL {
    url.appending(path: name, directoryHint: .notDirectory)
  }

  deinit {
    try? FileManager.default.removeItem(at: url)
  }
}
