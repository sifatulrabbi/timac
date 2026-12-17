import AppKit
import os
import TimacCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private static let log = Logger(subsystem: "dev.sifatul.timac", category: "shell")
  private var controller: TimerController?
  private var statusItem: StatusItemController?
  private var mainWindow: MainWindowController?
  private var navigation: MainWindowNavigation?
  private var ticker: Ticker?
  private var menuBarLoop: MenuBarLoop?
  private var focusMusicLoop: FocusMusicLoop?
  private var pendingURLs: [URL] = []
  private var instanceToYieldTo: AppInstance?
  private var handedOffURLs = false
  private var handoffObserver: (any NSObjectProtocol)?

  func applicationWillFinishLaunching(_ notification: Notification) {
    instanceToYieldTo = SingleInstance.runningInstanceToYieldTo(bundleIdentifier: Bundle.main.bundleIdentifier)
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    if let running = instanceToYieldTo {
      Self.log.notice("Timac is already running as process \(running.pid); handing off and quitting")
      if !handedOffURLs {
        Handoff.send([])
        NSRunningApplication(processIdentifier: running.pid)?.activate(from: .current, options: [])
      }
      NSApp.terminate(nil)
      return
    }
    let notices = DataFileNotices(directory: DataDirectory.resolve())
    let controller = AppComposition.makeController(dataDirectory: notices.directory, notices: notices)
    let actions = makeActions()
    self.controller = controller
    let navigation = MainWindowNavigation.opening(controller)
    self.navigation = navigation
    mainWindow = MainWindowController { [controller] in
      NSHostingController(rootView: MainWindowView(controller: controller, actions: actions, navigation: navigation))
    }
    let statusItem = StatusItemController(controller: controller, notices: notices, actions: actions)
    let ticker = Ticker { [weak self] in self?.tick() }
    self.statusItem = statusItem
    self.ticker = ticker
    menuBarLoop = MenuBarLoop(controller: controller, render: statusItem.render, schedule: ticker.schedule)
    focusMusicLoop = FocusMusicLoop(controller: controller, player: LoopingAudioPlayer())
    NSApp.mainMenu = MainMenu.make(openSettings: #selector(openSettings), target: self)

    observeSystemClockEvents()
    menuBarLoop?.start()
    focusMusicLoop?.start()
    requestNotificationPermissionIfUndetermined(controller)
    handoffObserver = Handoff.receive { [weak self] urls in
      urls.isEmpty ? self?.openMainWindow() : self?.handle(urls)
    }
    handle(pendingURLs)
    pendingURLs = []
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    if instanceToYieldTo != nil {
      Handoff.send(urls)
      handedOffURLs = true
      return
    }
    guard controller != nil else {
      pendingURLs += urls
      return
    }
    handle(urls)
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if !flag { openMainWindow() }
    return true
  }

  @objc private func openMainWindow() {
    statusItem?.closePopover()
    mainWindow?.show()
  }

  @objc private func openSettings() {
    navigation?.selection = .general
    openMainWindow()
  }

  private func makeActions() -> ShellActions {
    ShellActions(
      openMainWindow: { [weak self] in self?.openMainWindow() },
      openSettings: { [weak self] in self?.openSettings() },
      quit: { NSApp.terminate(nil) },
      openNotificationSettings: {
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(bundleID)")!
        NSWorkspace.shared.open(url)
      },
      revealInFinder: { NSWorkspace.shared.activateFileViewerSelecting([$0]) },
      chooseAudioFile: {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = false
        panel.message = "Choose music to play during focus blocks"
        return panel.runModal() == .OK ? panel.url : nil
      },
      isLaunchAtLoginEnabled: { LaunchAtLogin.isEnabled },
      setLaunchAtLogin: { LaunchAtLogin.setEnabled($0) })
  }

  private func handle(_ urls: [URL]) {
    guard let controller else { return }
    for url in urls {
      guard let command = TimacURLCommand(url: url) else {
        Self.log.error("Ignoring unrecognized URL \(url.absoluteString, privacy: .public)")
        continue
      }
      command.perform(on: controller)
    }
  }

  private func tick() {
    controller?.tick()
  }

  private func observeSystemClockEvents() {
    let workspace = NSWorkspace.shared.notificationCenter
    workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
    for name in [Notification.Name.NSSystemClockDidChange, .NSCalendarDayChanged] {
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.tick() }
      }
    }
  }

  private func requestNotificationPermissionIfUndetermined(_ controller: TimerController) {
    Task {
      await controller.settle()
      guard controller.notificationAuthorization == .notDetermined else { return }
      await controller.requestNotificationAuthorization()
    }
  }
}

extension TimacURLCommand {
  @MainActor
  func perform(on controller: TimerController) {
    switch self {
    case .timer(let duration, let name): controller.startTimer(duration: duration, name: name)
    case .focusBlock(let duration, let name): controller.startFocusBlock(duration: duration, name: name)
    case .stopwatch: controller.startStopwatch()
    case .pomodoro: controller.startPomodoro()
    case .routine(let name):
      guard let routine = controller.routines.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })
      else { return }
      controller.startRoutine(routine)
    case .pause: controller.pause()
    case .resume: controller.resume()
    case .toggle: controller.toggle()
    case .skip: controller.skip()
    case .stop: controller.stop()
    case .lap: controller.lap()
    }
  }
}
