import Foundation
import Observation
import TimacCore

@MainActor
protocol MusicPlayer {
  func play(_ track: URL)
  func pause()
}

@MainActor
final class FocusMusicLoop {
  private enum Command: Equatable {
    case play(URL)
    case pause
  }

  private let controller: TimerController
  private let player: any MusicPlayer
  private var lastCommand: Command?

  init(controller: TimerController, player: any MusicPlayer) {
    self.controller = controller
    self.player = player
  }

  func start() {
    withObservationTracking {
      apply(Self.command(for: controller.focusMusic))
    } onChange: { [weak self] in
      Task { @MainActor in self?.start() }
    }
  }

  private func apply(_ command: Command) {
    guard command != lastCommand else { return }
    lastCommand = command
    switch command {
    case .play(let track): player.play(track)
    case .pause: player.pause()
    }
  }

  private static func command(for music: FocusMusic?) -> Command {
    guard let music, music.isAudible else { return .pause }
    return .play(music.track)
  }
}
