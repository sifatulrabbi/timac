import Foundation
import Testing
import TimacCore

@MainActor
@Suite("Timer controller: focus music")
struct FocusMusicTests {
  let track = URL(filePath: "/Users/someone/Music/lofi.m4a")

  func launch(track: URL?, playsDuringFocus: Bool = true) async -> (Harness, TimerController) {
    let harness = Harness()
    harness.settingsStore.value = Settings(focusMusic: FocusMusicSettings(track: track, playsDuringFocus: playsDuringFocus))
    return (harness, await harness.launch())
  }

  @Test func playsWhileAFocusBlockRuns() async {
    let (_, controller) = await launch(track: track)

    controller.startFocusBlock(duration: 1_500)

    #expect(controller.focusMusic == FocusMusic(track: track, isSilenced: false, isAudible: true))
  }

  @Test func nothingWithoutASessionATrackOrTheSwitchOn() async {
    let (_, idle) = await launch(track: track)
    #expect(idle.focusMusic == nil)

    let (_, noTrack) = await launch(track: nil)
    noTrack.startFocusBlock(duration: 1_500)
    #expect(noTrack.focusMusic == nil)

    let (_, switchedOff) = await launch(track: track, playsDuringFocus: false)
    switchedOff.startFocusBlock(duration: 1_500)
    #expect(switchedOff.focusMusic == nil)
  }

  @Test func onlyFocusBlocksGetMusic() async {
    let (_, controller) = await launch(track: track)

    controller.startTimer(duration: 600)
    #expect(controller.focusMusic == nil)

    controller.startStopwatch()
    #expect(controller.focusMusic == nil)
  }

  @Test func pausingHoldsTheMusicAndResumingBringsItBack() async {
    let (_, controller) = await launch(track: track)
    controller.startFocusBlock(duration: 1_500)

    controller.pause()
    #expect(controller.focusMusic?.isAudible == false)

    controller.resume()
    #expect(controller.focusMusic?.isAudible == true)
  }

  @Test func restBlocksAreQuietAndTheNextFocusBlockPlaysAgain() async {
    let (harness, controller) = await launch(track: track)
    controller.startRoutine(routine([block("Write", .focus, 60), block("Walk", .rest, 60), block("Edit", .focus, 60)]))

    await harness.tick(controller, after: 61)
    #expect(controller.focusMusic == nil)

    await harness.tick(controller, after: 60)
    #expect(controller.focusMusic?.isAudible == true)
  }

  @Test func aFocusBlockWaitingToBeStartedIsQuiet() async {
    let (harness, controller) = await launch(track: track)
    controller.startRoutine(routine([block("Walk", .rest, 60), block("Write", .focus, 60)], autoAdvance: false))

    await harness.tick(controller, after: 61)

    #expect(controller.snapshot?.status == .awaitingUser)
    #expect(controller.focusMusic?.isAudible == false)
  }

  @Test func silencingLastsForTheRestOfTheSession() async {
    let (harness, controller) = await launch(track: track)
    controller.startRoutine(routine([block("Write", .focus, 60), block("Walk", .rest, 60), block("Edit", .focus, 60)]))

    controller.setMusicSilenced(true)
    #expect(controller.focusMusic == FocusMusic(track: track, isSilenced: true, isAudible: false))

    await harness.tick(controller, after: 61)
    await harness.tick(controller, after: 60)
    #expect(controller.snapshot?.countdown?.block.name == "Edit")
    #expect(controller.focusMusic == FocusMusic(track: track, isSilenced: true, isAudible: false))

    controller.setMusicSilenced(false)
    #expect(controller.focusMusic?.isAudible == true)
  }

  @Test func aNewSessionStartsWithTheMusicOn() async {
    let (_, controller) = await launch(track: track)
    controller.startFocusBlock(duration: 1_500)
    controller.setMusicSilenced(true)

    controller.startFocusBlock(duration: 1_500)

    #expect(controller.focusMusic?.isAudible == true)
  }

  @Test func choosingATrackMidBlockStartsIt() async {
    let (_, controller) = await launch(track: nil)
    controller.startFocusBlock(duration: 1_500)

    var settings = controller.settings
    settings.focusMusic.track = track
    controller.updateSettings(settings)

    #expect(controller.focusMusic?.isAudible == true)
  }
}
