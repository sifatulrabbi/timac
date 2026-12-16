import AppKit
import TimacCore

@MainActor
struct SystemClock: WallClock {
  func now() -> Date { Date() }
}

@MainActor
struct SoundChime: Chime {
  func play() {
    NSSound(named: "Glass")?.play()
  }
}
