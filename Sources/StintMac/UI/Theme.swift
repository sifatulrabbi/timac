import AppKit
import StintCore
import SwiftUI

enum Theme {
  static let lamp = adaptive(light: 0xE89A12, dark: 0xF2B84B)
  static let lampInk = adaptive(light: 0x965A00, dark: 0xF5C76A)
  static let dusk = adaptive(light: 0x6271E6, dark: 0x9AA8FF)
  static let duskInk = adaptive(light: 0x3F4EC4, dark: 0xB3BDFF)
  static let onLamp = adaptive(light: 0x2B1A00, dark: 0x2B1A00)
  static let onDusk = adaptive(light: 0xFFFFFF, dark: 0x111842)
  static let slate = adaptive(light: 0x77726B, dark: 0xB4AFA8)
  static let slateInk = adaptive(light: 0x55514B, dark: 0xDAD5CD)
  static let onSlate = adaptive(light: 0xFFFFFF, dark: 0x22201D)
  static let track = Color.primary.opacity(0.09)

  static func fill(_ kind: BlockKind) -> Color {
    switch kind {
    case .focus: lamp
    case .rest: dusk
    case .timer: slate
    }
  }

  static func ink(_ kind: BlockKind) -> Color {
    switch kind {
    case .focus: lampInk
    case .rest: duskInk
    case .timer: slateInk
    }
  }

  static func onFill(_ kind: BlockKind) -> Color {
    switch kind {
    case .focus: onLamp
    case .rest: onDusk
    case .timer: onSlate
    }
  }

  static func kindName(_ kind: BlockKind) -> String {
    switch kind {
    case .focus: "Focus"
    case .rest: "Rest"
    case .timer: "Timer"
    }
  }

  static func kindTag(for block: Block) -> String? {
    guard block.kind != .timer else { return nil }
    let word = kindName(block.kind)
    return block.name.caseInsensitiveCompare(word) == .orderedSame ? nil : word.lowercased()
  }

  private static func adaptive(light: UInt32, dark: UInt32) -> Color {
    Color(nsColor: NSColor(name: nil) { appearance in
      let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
      return NSColor(hex: isDark ? dark : light)
    })
  }
}

extension NSColor {
  convenience init(hex: UInt32) {
    self.init(
      srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
      green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255,
      alpha: 1)
  }
}

struct KindSwatch: View {
  let kind: BlockKind
  var size: CGFloat = 9

  var body: some View {
    Canvas { context, canvasSize in
      let rect = CGRect(origin: .zero, size: canvasSize)
      let shape = Path(roundedRect: rect, cornerRadius: size * 0.28)
      KindPaint.fill(shape, in: rect, kind: kind, emphasis: .full, context: &context)
    }
    .frame(width: size, height: size)
    .accessibilityLabel(Theme.kindName(kind))
  }
}

enum KindPaint {
  enum Emphasis {
    case full
    case muted
    case faint
  }

  static func fill(_ shape: Path, in rect: CGRect, kind: BlockKind, emphasis: Emphasis, context: inout GraphicsContext) {
    let color = Theme.fill(kind)
    switch kind {
    case .focus:
      let opacity: Double = switch emphasis {
      case .full: 1
      case .muted: 0.55
      case .faint: 0.22
      }
      context.fill(shape, with: .color(color.opacity(opacity)))
    case .rest:
      let (base, stripes): (Double, Double) = switch emphasis {
      case .full: (0.32, 1)
      case .muted: (0.2, 0.6)
      case .faint: (0.1, 0.32)
      }
      context.fill(shape, with: .color(color.opacity(base)))
      var stripeContext = context
      stripeContext.clip(to: shape)
      stripeContext.stroke(hatch(in: rect), with: .color(color.opacity(stripes)), lineWidth: 1.4)
    case .timer:
      let (base, edge): (Double, Double) = switch emphasis {
      case .full: (0.3, 1)
      case .muted: (0.18, 0.6)
      case .faint: (0.1, 0.35)
      }
      context.fill(shape, with: .color(color.opacity(base)))
      var edgeContext = context
      edgeContext.clip(to: shape)
      edgeContext.stroke(shape, with: .color(color.opacity(edge)), lineWidth: 2.5)
    }
  }

  private static func hatch(in rect: CGRect) -> Path {
    let pitch: CGFloat = 4
    var path = Path()
    var x = rect.minX - rect.height
    while x < rect.maxX + rect.height {
      path.move(to: CGPoint(x: x, y: rect.maxY))
      path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
      x += pitch
    }
    return path
  }
}
