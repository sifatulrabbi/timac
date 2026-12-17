import AppKit
import TimacCore
import TimacMac
import SwiftUI

@MainActor
struct Scenario {
  enum Surface {
    case popover
    case window
    case glyphs
  }

  let name: String
  let surface: Surface
  let prepare: () async -> AnyView
}

@MainActor
enum Scenarios {
  static let all: [Scenario] = [
    popover("popover-idle") { fixture in
      fixture.controller.updateSettings(fixture.controller.settings)
    },
    popover("popover-running-focus", focusEarlierToday: 95 * 60) { fixture in
      fixture.controller.startRoutine(.deepWorkDay())
      fixture.advance(by: 2 * 3600 + 20 * 60 + 47 * 60 + 12)
    },
    popover("popover-running-rest", focusEarlierToday: 50 * 60) { fixture in
      fixture.controller.startPomodoro()
      fixture.advance(by: 25 * 60 + 108)
    },
    popover("popover-running-timer") { fixture in
      fixture.controller.startTimer(duration: 10 * 60, name: "Tea")
      fixture.advance(by: 3 * 60 + 21)
    },
    popover("popover-paused", focusEarlierToday: 3600) { fixture in
      fixture.controller.startFocusBlock(duration: 2 * 3600, name: "Write the RFC")
      fixture.advance(by: 47 * 60 + 20)
      fixture.controller.pause()
      fixture.advance(by: 300)
    },
    popover("popover-paused-timer") { fixture in
      fixture.controller.startTimer(duration: 3 * 86_400)
      fixture.advance(by: 4 * 3600)
      fixture.controller.pause()
    },
    popover("popover-awaiting-user", focusEarlierToday: 2 * 3600) { fixture in
      var routine = Routine.deepWorkDay()
      routine.autoAdvance = false
      fixture.controller.startRoutine(routine)
      fixture.advance(by: 2 * 3600)
    },
    popover("popover-stopwatch-laps") { fixture in
      fixture.controller.startStopwatch()
      for split in [312.0, 298, 341, 287, 305, 330] {
        fixture.advance(by: split)
        fixture.controller.lap()
      }
      fixture.advance(by: 74)
    },
    popover("popover-finished", focusEarlierToday: 4 * 3600 + 25 * 60) { fixture in
      fixture.controller.startFocusBlock(duration: 90 * 60, name: "Deep Work")
      fixture.advance(by: 90 * 60 + 5)
    },
    popover("popover-finished-timer", focusEarlierToday: 50 * 60) { fixture in
      fixture.controller.startTimer(duration: 10 * 60, name: "Tea")
      fixture.advance(by: 10 * 60 + 5)
    },
    popover("popover-notifications-denied", authorization: .denied) { _ in },
    popover("popover-data-file-set-aside") { fixture in
      fixture.notices.record(DataFileIssue(file: "routines.json", kind: .setAside(keptAs: "routines.json.corrupt-20261216T091500Z")))
    },
    window("window-routine-editor") { fixture in
      .routine(fixture.controller.routines[1].id)
    },
    window("window-routine-editor-repeating") { fixture in
      var routine = Routine(
        name: "Morning",
        blocks: [
          Block(name: "Plan the day", kind: .focus, duration: 15 * 60),
          Block(name: "Inbox", kind: .focus, duration: 45 * 60),
          Block(name: "Stretch", kind: .rest, duration: 5 * 60),
          Block(name: "Code review", kind: .focus, duration: 3600),
        ],
        repetition: .times(3), autoAdvance: false)
      routine.name = "Morning"
      fixture.controller.createRoutine(routine)
      return .routine(routine.id)
    },
    window("window-routine-editor-name-missing") { fixture in
      var routine = fixture.controller.routines[1]
      routine.name = ""
      fixture.controller.updateRoutine(routine)
      return .routine(routine.id)
    },
    popover("popover-focus-music") { fixture in
      fixture.chooseMusic()
      fixture.controller.startFocusBlock(duration: 50 * 60, name: "Write")
      fixture.advance(by: 12 * 60)
    },
    popover("popover-routine-focus-music") { fixture in
      fixture.chooseMusic()
      fixture.controller.startRoutine(Routine.deepWorkDay())
      fixture.advance(by: 12 * 60)
    },
    popover("popover-focus-music-silenced") { fixture in
      fixture.chooseMusic()
      fixture.controller.startFocusBlock(duration: 50 * 60, name: "Write")
      fixture.advance(by: 12 * 60)
      fixture.controller.setMusicSilenced(true)
    },
    window("window-pomodoro") { _ in .pomodoro },
    window("window-general-music") { fixture in
      fixture.chooseMusic()
      return .general
    },
    window("window-general") { _ in .general },
    window("window-general-denied", authorization: .denied) { _ in .general },
    Scenario(name: "menubar-glyphs", surface: .glyphs) { AnyView(GlyphSheet()) },
  ]

  static func popover(
    _ name: String,
    authorization: NotificationAuthorization = .authorized,
    focusEarlierToday: TimeInterval = 0,
    _ setUp: @escaping (Fixture) -> Void
  ) -> Scenario {
    Scenario(name: name, surface: .popover) {
      let fixture = Fixture(authorization: authorization, focusEarlierToday: focusEarlierToday)
      setUp(fixture)
      await fixture.settle()
      return AnyView(PopoverView(controller: fixture.controller, notices: fixture.notices, actions: .inert))
    }
  }

  static func window(
    _ name: String,
    authorization: NotificationAuthorization = .authorized,
    _ select: @escaping (Fixture) -> MainSection
  ) -> Scenario {
    Scenario(name: name, surface: .window) {
      let fixture = Fixture(authorization: authorization)
      let section = select(fixture)
      await fixture.settle()
      return AnyView(MainWindowView(
        controller: fixture.controller, actions: .inert, navigation: MainWindowNavigation(selection: section)))
    }
  }
}

private struct GlyphSheet: View {
  private static let steps: [Double] = [0, 0.1, 0.25, 0.5, 0.75, 0.95]

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      row(.focus)
      row(.rest)
      row(.timer)
      HStack(spacing: 14) {
        glyph(MenuBarContent.idle)
        glyph(MenuBarContent(symbolName: "stopwatch", text: "12:04", activity: .running))
      }
    }
    .padding(14)
  }

  private func row(_ kind: BlockKind) -> some View {
    HStack(spacing: 14) {
      ForEach(Self.steps, id: \.self) { progress in
        glyph(MenuBarContent(symbolName: "", text: "25:00", activity: .running, progress: progress, blockKind: kind))
      }
    }
  }

  private func glyph(_ content: MenuBarContent) -> some View {
    HStack(spacing: 4) {
      Image(nsImage: MenuBarGlyph.image(for: content))
        .renderingMode(.template)
        .foregroundStyle(.primary)
      Text(content.text ?? "")
        .font(.system(size: NSFont.menuBarFont(ofSize: 0).pointSize).monospacedDigit())
    }
  }
}

final class OffscreenWindow: NSWindow {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }

  override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

@MainActor
enum Renderer {
  private static var offscreenOrigin: NSPoint {
    let union = NSScreen.screens.reduce(NSRect.zero) { $0.union($1.frame) }
    return NSPoint(x: union.minX - 4_000, y: union.minY - 4_000)
  }

  static func render(_ scenario: Scenario, appearance: NSAppearance.Name, to directory: URL) async throws -> URL {
    NSApp.appearance = NSAppearance(named: appearance)
    let content = await scenario.prepare()
    let window: NSWindow
    switch scenario.surface {
    case .window:
      let hosting = NSHostingController(rootView: content)
      window = MainWindowController.makeWindow(content: hosting, windowType: OffscreenWindow.self)
    case .popover, .glyphs:
      let host = NSHostingView(rootView: content)
      let size = host.fittingSize
      let material = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
      material.material = scenario.surface == .popover ? .popover : .menu
      material.blendingMode = .behindWindow
      material.state = .active
      host.frame = material.bounds
      host.autoresizingMask = [.width, .height]
      material.addSubview(host)
      window = OffscreenWindow(contentRect: material.frame, styleMask: [.borderless], backing: .buffered, defer: false)
      window.contentView = material
      window.isReleasedWhenClosed = false
      window.isOpaque = false
      window.backgroundColor = .clear
    }
    window.appearance = NSAppearance(named: appearance)
    window.setFrameOrigin(offscreenOrigin)
    window.orderFrontRegardless()
    try await Task.sleep(for: .milliseconds(450))

    let suffix = appearance == .darkAqua ? "dark" : "light"
    let file = directory.appending(path: "\(scenario.name)-\(suffix).png")
    defer {
      window.orderOut(nil)
      window.close()
    }
    guard let frameView = window.contentView?.superview else { throw RenderError.capture(scenario.name) }
    if scenario.surface == .window {
      settleVibrancy(in: frameView)
      try await Task.sleep(for: .milliseconds(150))
    }
    frameView.layoutSubtreeIfNeeded()
    frameView.displayIfNeeded()
    let bounds = frameView.bounds
    guard let rep = frameView.bitmapImageRepForCachingDisplay(in: bounds) else { throw RenderError.capture(scenario.name) }
    NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
      frameView.cacheDisplay(in: bounds, to: rep)
    }
    guard let png = rep.representation(using: .png, properties: [:]) else { throw RenderError.capture(scenario.name) }
    try png.write(to: file)
    return file
  }

  private static func settleVibrancy(in view: NSView) {
    if let material = view as? NSVisualEffectView { material.state = .inactive }
    view.subviews.forEach(settleVibrancy)
  }

  enum RenderError: Error {
    case capture(String)
  }
}

let outputDirectory = URL(filePath: CommandLine.arguments.dropFirst().first ?? "build/snapshots", directoryHint: .isDirectory)
NSApplication.shared.setActivationPolicy(.accessory)

Task { @MainActor in
  do {
    try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
    for scenario in Scenarios.all {
      for appearance in [NSAppearance.Name.darkAqua, .aqua] {
        let file = try await Renderer.render(scenario, appearance: appearance, to: outputDirectory)
        print(file.path(percentEncoded: false))
      }
    }
    exit(0)
  } catch {
    FileHandle.standardError.write(Data("snapshots failed: \(error)\n".utf8))
    exit(1)
  }
}
RunLoop.main.run()
