import AVFoundation
import os

@MainActor
final class LoopingAudioPlayer: MusicPlayer {
  private static let log = Logger(subsystem: "dev.sifatul.timac", category: "music")
  private static let fadeIn: TimeInterval = 2
  private var player: AVAudioPlayer?

  func play(_ track: URL) {
    if player?.url != track {
      player?.stop()
      player = Self.load(track)
    }
    guard let player else { return }
    player.volume = 0
    player.play()
    player.setVolume(1, fadeDuration: Self.fadeIn)
  }

  func pause() {
    player?.pause()
  }

  var isPlaying: Bool { player?.isPlaying ?? false }

  private static func load(_ track: URL) -> AVAudioPlayer? {
    do {
      let player = try AVAudioPlayer(contentsOf: track)
      player.numberOfLoops = -1
      player.prepareToPlay()
      return player
    } catch {
      log.error("Cannot play \(track.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
      return nil
    }
  }
}
