import Foundation

enum DataDirectory {
  static let environmentKey = "TIMAC_HOME"

  static func resolve(
    environment: [String: String] = ProcessInfo.processInfo.environment,
    home: URL = FileManager.default.homeDirectoryForCurrentUser
  ) -> URL {
    if let override = environment[environmentKey]?.trimmingCharacters(in: .whitespaces), !override.isEmpty {
      return URL(filePath: override, directoryHint: .isDirectory)
    }
    return home.appending(path: "Library/Application Support/Timac", directoryHint: .isDirectory)
  }
}
