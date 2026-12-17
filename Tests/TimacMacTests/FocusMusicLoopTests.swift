import Foundation
import TimacCore
import Testing
@testable import TimacMac

@MainActor
final class RecordingPlayer: MusicPlayer {
  enum Call: Equatable {
    case play(URL)
    case pause
  }

  var calls: [Call] = []

  func play(_ track: URL) { calls.append(.play(track)) }
  func pause() { calls.append(.pause) }
}

@MainActor
final class FocusMusicLoopTests {
  let directory = TemporaryDirectory()
  let clock = SteppedClock()
  let player = RecordingPlayer()
  let track = URL(filePath: "/Users/someone/Music/lofi.m4a")

  func startLoop(on controller: TimerController) -> FocusMusicLoop {
    let loop = FocusMusicLoop(controller: controller, player: player)
    loop.start()
    return loop
  }

  func letObservationCatchUp() async {
    for _ in 0..<50 { await Task.yield() }
  }

  func controllerWithTrack() -> TimerController {
    let controller = makeController(in: directory, clock: clock)
    var settings = controller.settings
    settings.focusMusic.track = track
    controller.updateSettings(settings)
    return controller
  }

  @Test func ticksDoNotRepeatTheCommand() async {
    let controller = controllerWithTrack()
    let loop = startLoop(on: controller)
    controller.startFocusBlock(duration: 600)
    await letObservationCatchUp()

    for _ in 0..<3 {
      clock.current += 1
      controller.tick()
      await letObservationCatchUp()
    }

    #expect(player.calls == [.pause, .play(track)])
    withExtendedLifetime(loop) {}
  }

  @Test func pausingSilencingAndStoppingPauseThePlayer() async {
    let controller = controllerWithTrack()
    let loop = startLoop(on: controller)
    controller.startFocusBlock(duration: 600)
    await letObservationCatchUp()

    controller.pause()
    await letObservationCatchUp()
    controller.resume()
    await letObservationCatchUp()
    controller.setMusicSilenced(true)
    await letObservationCatchUp()
    controller.setMusicSilenced(false)
    await letObservationCatchUp()
    controller.stop()
    await letObservationCatchUp()

    #expect(player.calls == [.pause, .play(track), .pause, .play(track), .pause, .play(track), .pause])
    withExtendedLifetime(loop) {}
  }
}
