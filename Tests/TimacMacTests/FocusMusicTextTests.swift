import Foundation
import Testing
@testable import TimacMac

struct FocusMusicTextTests {
  let track = URL(filePath: "/Users/someone/Music/lofi mix.m4a")

  @Test func namesTheChosenFile() {
    #expect(FocusMusicText.detail(for: track, fileExists: { _ in true }) == "lofi mix.m4a")
  }

  @Test func saysWhenTheChosenFileIsGone() {
    #expect(FocusMusicText.detail(for: track, fileExists: { _ in false }) == "Cannot find lofi mix.m4a. Choose it again.")
  }

  @Test func invitesAChoiceWhenThereIsNone() {
    #expect(FocusMusicText.detail(for: nil) == "Pick an audio file to play while a focus block runs.")
  }
}
