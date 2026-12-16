import AppKit
import StintCore
import SwiftUI

@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
  private let makeContent: () -> NSViewController
  private var window: NSWindow?

  init(makeContent: @escaping () -> NSViewController) {
    self.makeContent = makeContent
  }

  func show() {
    let window = self.window ?? makeWindow()
    self.window = window
    NSApp.setActivationPolicy(.regular)
    window.makeKeyAndOrderFront(nil)
    NSApp.activate()
  }

  func windowWillClose(_ notification: Notification) {
    NSApp.setActivationPolicy(.accessory)
  }

  private func makeWindow() -> NSWindow {
    let window = NSWindow(contentViewController: makeContent())
    window.title = "Stint"
    window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
    window.setContentSize(NSSize(width: 760, height: 520))
    window.contentMinSize = NSSize(width: 640, height: 420)
    window.isReleasedWhenClosed = false
    window.setFrameAutosaveName("StintMainWindow")
    window.delegate = self
    if !window.setFrameUsingName("StintMainWindow") { window.center() }
    return window
  }
}

@MainActor
enum MainMenu {
  static func make(openMainWindow: Selector, target: AnyObject) -> NSMenu {
    let main = NSMenu()

    let appMenu = NSMenu(title: "Stint")
    appMenu.addItem(withTitle: "About Stint", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
    appMenu.addItem(.separator())
    let settings = appMenu.addItem(withTitle: "Settings…", action: openMainWindow, keyEquivalent: ",")
    settings.target = target
    appMenu.addItem(.separator())
    appMenu.addItem(withTitle: "Hide Stint", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    appMenu.addItem(.separator())
    appMenu.addItem(withTitle: "Quit Stint", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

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
