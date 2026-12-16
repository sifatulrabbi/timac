import AppKit
import StintCore
import SwiftUI

@MainActor
final class StatusItemController: NSObject {
  private let controller: TimerController
  private let actions: ShellActions
  private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let popover = NSPopover()
  private let contextMenu = NSMenu()
  private var renderedContent: MenuBarContent?

  init(controller: TimerController, actions: ShellActions) {
    self.controller = controller
    self.actions = actions
    super.init()
    configureButton()
    configurePopover()
    configureContextMenu()
  }

  var isPopoverShown: Bool { popover.isShown }

  func render(_ content: MenuBarContent) {
    guard content != renderedContent, let button = statusItem.button else { return }
    renderedContent = content
    let image = NSImage(systemSymbolName: content.symbolName, accessibilityDescription: "Stint")
    image?.isTemplate = true
    button.image = image
    button.title = content.text.map { " \($0)" } ?? ""
    button.imagePosition = content.text == nil ? .imageOnly : .imageLeading
    button.appearsDisabled = content.isDimmed
    button.setAccessibilityTitle(content.text ?? "")
  }

  func closePopover() {
    popover.performClose(nil)
  }

  private func configureButton() {
    guard let button = statusItem.button else { return }
    let menuBarSize = NSFont.menuBarFont(ofSize: 0).pointSize
    button.font = .monospacedDigitSystemFont(ofSize: menuBarSize, weight: .regular)
    button.target = self
    button.action = #selector(statusItemClicked(_:))
    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    statusItem.autosaveName = "StintStatusItem"
    render(.idle)
  }

  private func configurePopover() {
    popover.behavior = .transient
    let hosting = NSHostingController(rootView: PopoverView(controller: controller, actions: actions))
    hosting.sizingOptions = .preferredContentSize
    popover.contentViewController = hosting
  }

  private func configureContextMenu() {
    let open = NSMenuItem(title: "Open Stint", action: #selector(openMainWindow), keyEquivalent: "")
    open.target = self
    let quit = NSMenuItem(title: "Quit Stint", action: #selector(quit), keyEquivalent: "q")
    quit.target = self
    contextMenu.items = [open, .separator(), quit]
  }

  @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
    let event = NSApp.currentEvent
    let wantsMenu = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
    wantsMenu ? showContextMenu() : togglePopover(sender)
  }

  private func togglePopover(_ button: NSStatusBarButton) {
    if popover.isShown {
      popover.performClose(nil)
      return
    }
    controller.tick()
    NSApp.activate()
    popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    popover.contentViewController?.view.window?.makeKey()
    Task { await controller.refreshNotificationAuthorization() }
  }

  private func showContextMenu() {
    popover.performClose(nil)
    statusItem.menu = contextMenu
    statusItem.button?.performClick(nil)
    statusItem.menu = nil
  }

  @objc private func openMainWindow() { actions.openMainWindow() }
  @objc private func quit() { actions.quit() }
}
