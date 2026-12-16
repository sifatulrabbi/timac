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
    popover.behavior = .transient
    configureContextMenu()
  }

  var isPopoverShown: Bool { popover.isShown }

  func render(_ content: MenuBarContent) {
    guard content != renderedContent, let button = statusItem.button else { return }
    renderedContent = content
    StatusItemLook(content).apply(to: button)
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

  private func installFreshPopoverContent() {
    let hosting = NSHostingController(rootView: PopoverView(controller: controller, actions: actions))
    hosting.sizingOptions = .preferredContentSize
    popover.contentViewController = hosting
  }

  private func configureContextMenu() {
    let open = NSMenuItem(title: "Open Stint", action: #selector(openMainWindow), keyEquivalent: "")
    open.target = self
    let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
    settings.target = self
    let quit = NSMenuItem(title: "Quit Stint", action: #selector(quit), keyEquivalent: "q")
    quit.target = self
    contextMenu.items = [open, settings, .separator(), quit]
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
    installFreshPopoverContent()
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
  @objc private func openSettings() { actions.openSettings() }
  @objc private func quit() { actions.quit() }
}

struct StatusItemLook: Equatable {
  let content: MenuBarContent
  let title: String
  let imagePosition: NSControl.ImagePosition
  let appearsDisabled: Bool
  let accessibilityValue: String?

  init(_ content: MenuBarContent) {
    self.content = content
    title = content.text.map { " \($0)" } ?? ""
    imagePosition = content.text == nil ? .imageOnly : .imageLeading
    appearsDisabled = content.isDimmed
    accessibilityValue =
      switch content.activity {
      case .paused: "Paused"
      case .awaitingUser: "Waiting for you"
      case .idle, .running: nil
      }
  }

  @MainActor
  func apply(to button: NSStatusBarButton) {
    button.image = MenuBarGlyph.image(for: content)
    button.title = title
    button.imagePosition = imagePosition
    button.appearsDisabled = appearsDisabled
    button.setAccessibilityValue(accessibilityValue)
  }
}

@MainActor
package enum MenuBarGlyph {
  static let size = NSSize(width: 16, height: 16)

  package static func image(for content: MenuBarContent) -> NSImage {
    guard let progress = content.progress, let kind = content.blockKind else {
      let symbol = NSImage(systemSymbolName: content.symbolName, accessibilityDescription: "Stint") ?? NSImage()
      symbol.isTemplate = true
      return symbol
    }
    let image = NSImage(size: size, flipped: false) { rect in
      draw(progress: progress, kind: kind, in: rect)
      return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Stint"
    return image
  }

  private static func draw(progress: Double, kind: BlockKind, in rect: NSRect) {
    let center = NSPoint(x: rect.midX, y: rect.midY)
    let radius: CGFloat = 6.75
    NSColor.black.setStroke()
    NSColor.black.setFill()
    let startAngle: CGFloat = 90
    let endAngle = startAngle - 360 * CGFloat(progress)
    switch kind {
    case .focus:
      let ring = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
      ring.lineWidth = 1.5
      ring.stroke()
      guard progress > 0 else { return }
      let pie = NSBezierPath()
      pie.move(to: center)
      pie.appendArc(withCenter: center, radius: radius - 2.25, startAngle: startAngle, endAngle: endAngle, clockwise: true)
      pie.close()
      pie.fill()
    case .rest:
      let track = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
      track.lineWidth = 1
      let dash: [CGFloat] = [1.2, 1.6]
      track.setLineDash(dash, count: dash.count, phase: 0)
      track.stroke()
      guard progress > 0 else { return }
      let arc = NSBezierPath()
      arc.appendArc(withCenter: center, radius: radius - 1.25, startAngle: startAngle, endAngle: endAngle, clockwise: true)
      arc.lineWidth = 2.5
      arc.lineCapStyle = .butt
      arc.stroke()
    case .timer:
      let ring = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
      ring.lineWidth = 1
      ring.stroke()
      guard progress > 0 else { return }
      let arc = NSBezierPath()
      arc.appendArc(withCenter: center, radius: radius - 1.25, startAngle: startAngle, endAngle: endAngle, clockwise: true)
      arc.lineWidth = 2.5
      arc.lineCapStyle = .butt
      arc.stroke()
    }
  }
}
