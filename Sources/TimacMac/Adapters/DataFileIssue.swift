import Foundation
import Observation

package struct DataFileIssue: Hashable, Sendable {
  package enum Kind: Hashable, Sendable {
    case cannotOpen
    case partlyRead
    case setAside(keptAs: String)
  }

  package let file: String
  package let kind: Kind

  package init(file: String, kind: Kind) {
    self.file = file
    self.kind = kind
  }

  package var message: String {
    switch kind {
    case .cannotOpen:
      "Timac could not open \(file) and left it as it is. Until it can, Timac uses its defaults."
    case .partlyRead:
      "Some of \(file) could not be read. Timac keeps a copy of the original before it next saves."
    case .setAside(let keptAs):
      "\(file) could not be read, so Timac kept it as \(keptAs) and carried on without it."
    }
  }
}

@MainActor
@Observable
package final class DataFileNotices {
  package let directory: URL
  package private(set) var issues: [DataFileIssue] = []

  package init(directory: URL) {
    self.directory = directory
  }

  package func record(_ issue: DataFileIssue) {
    issues.removeAll { $0.file == issue.file }
    issues.append(issue)
  }

  package func dismiss() {
    issues = []
  }

  package func location(of issue: DataFileIssue) -> URL {
    switch issue.kind {
    case .setAside(let keptAs): directory.appending(path: keptAs, directoryHint: .notDirectory)
    case .cannotOpen, .partlyRead: directory.appending(path: issue.file, directoryHint: .notDirectory)
    }
  }
}
