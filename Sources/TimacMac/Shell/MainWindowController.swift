import AppKit
import TimacCore
import SwiftUI

@MainActor
package final class MainWindowController: NSObject, NSWindowDelegate {
  private let makeContent: () -> NSViewController
  private var window: NSWindow?

  init(makeContent: @escaping () -> NSViewController) {
    self.makeContent = makeContent
  }

  func show() {
    let window = self.window ?? makeWindow()
    self.window = window
    NSApp.setActivationPolicy(.regular)
    bringToFront(window)
    DispatchQueue.main.async { [weak self] in
      guard let window = self?.window, window.isVisible, !NSApp.isActive || !window.isKeyWindow else { return }
      self?.bringToFront(window)
    }
  }

  package func windowWillClose(_ notification: Notification) {
    NSApp.setActivationPolicy(.accessory)
  }

  private func bringToFront(_ window: NSWindow) {
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    window.orderFrontRegardless()
  }

  private func makeWindow() -> NSWindow {
    let window = Self.makeWindow(content: makeContent())
    window.setFrameAutosaveName("TimacMainWindow")
    window.delegate = self
    if !window.setFrameUsingName("TimacMainWindow") { window.center() }
    return window
  }

  package static func makeWindow(content: NSViewController, windowType: NSWindow.Type = NSWindow.self) -> NSWindow {
    let window = windowType.init(
      contentRect: NSRect(x: 0, y: 0, width: 860, height: 600),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    window.contentViewController = content
    window.title = "Timac"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.setContentSize(NSSize(width: 860, height: 600))
    window.contentMinSize = NSSize(width: 720, height: 500)
    window.isReleasedWhenClosed = false
    return window
  }
}

@MainActor
enum MainMenu {
  static func make(openSettings: Selector, target: AnyObject) -> NSMenu {
    let main = NSMenu()

    let appMenu = NSMenu(title: "Timac")
    appMenu.addItem(withTitle: "About Timac", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
    appMenu.addItem(.separator())
    let settings = appMenu.addItem(withTitle: "Settings…", action: openSettings, keyEquivalent: ",")
    settings.target = target
    appMenu.addItem(.separator())
    appMenu.addItem(withTitle: "Hide Timac", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    appMenu.addItem(.separator())
    appMenu.addItem(withTitle: "Quit Timac", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

    let editMenu = NSMenu(title: "Edit")
    editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
    editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
    editMenu.addItem(.separator())
    editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

    let windowMenu = NSMenu(title: "Window")
    windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
    windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

    for submenu in [appMenu, editMenu, windowMenu] {
      main.addItem(withTitle: submenu.title, action: nil, keyEquivalent: "").submenu = submenu
    }
    NSApp.windowsMenu = windowMenu
    return main
  }
}
