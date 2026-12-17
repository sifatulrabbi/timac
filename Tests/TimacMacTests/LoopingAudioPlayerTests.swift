import AVFoundation
import Testing
@testable import TimacMac

@MainActor
final class LoopingAudioPlayerTests {
  let directory = TemporaryDirectory()

  func silence(_ name: String) throws -> URL {
    try FileManager.default.createDirectory(at: directory.url, withIntermediateDirectories: true)
    let url = directory.file(name)
    let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)!
    let file = try AVAudioFile(forWriting: url, settings: format.settings)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44_100)!
    buffer.frameLength = 44_100
    try file.write(from: buffer)
    return url
  }

  @Test func playsPausesAndResumesATrack() throws {
    let track = try silence("quiet.caf")
    let player = LoopingAudioPlayer()

    player.play(track)
    #expect(player.isPlaying)

    player.pause()
    #expect(!player.isPlaying)

    player.play(track)
    #expect(player.isPlaying)
    player.pause()
  }

  @Test func aMissingTrackStaysQuietWithoutCrashing() {
    let player = LoopingAudioPlayer()

    player.play(directory.file("gone.m4a"))

    #expect(!player.isPlaying)
  }
}
