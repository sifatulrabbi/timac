import Foundation
import Testing
@testable import StintMac

struct DataDirectoryTests {
  let home = URL(filePath: "/Users/someone", directoryHint: .isDirectory)

  @Test func defaultsToApplicationSupport() {
    let directory = DataDirectory.resolve(environment: [:], home: home)
    #expect(directory.path(percentEncoded: false) == "/Users/someone/Library/Application Support/Stint/")
  }

  @Test func stintHomeOverridesTheDefault() {
    let directory = DataDirectory.resolve(environment: ["STINT_HOME": "/tmp/stint-e2e"], home: home)
    #expect(directory.path(percentEncoded: false) == "/tmp/stint-e2e/")
  }

  @Test func emptyStintHomeIsIgnored() {
    let directory = DataDirectory.resolve(environment: ["STINT_HOME": "  "], home: home)
    #expect(directory.path(percentEncoded: false) == "/Users/someone/Library/Application Support/Stint/")
  }
}
