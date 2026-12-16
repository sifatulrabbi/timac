import Foundation
import Testing
@testable import TimacMac

struct DataDirectoryTests {
  let home = URL(filePath: "/Users/someone", directoryHint: .isDirectory)

  @Test func defaultsToApplicationSupport() {
    let directory = DataDirectory.resolve(environment: [:], home: home)
    #expect(directory.path(percentEncoded: false) == "/Users/someone/Library/Application Support/Timac/")
  }

  @Test func timacHomeOverridesTheDefault() {
    let directory = DataDirectory.resolve(environment: ["TIMAC_HOME": "/tmp/timac-e2e"], home: home)
    #expect(directory.path(percentEncoded: false) == "/tmp/timac-e2e/")
  }

  @Test func emptyTimacHomeIsIgnored() {
    let directory = DataDirectory.resolve(environment: ["TIMAC_HOME": "  "], home: home)
    #expect(directory.path(percentEncoded: false) == "/Users/someone/Library/Application Support/Timac/")
  }
}
