import StintCore
import SwiftUI

struct ShapeStrip: View {
  struct Position: Hashable {
    let blockIndex: Int
    let progress: Double
  }

  let blocks: [Block]
  var position: Position?
  var height: CGFloat = 8
  var spacing: CGFloat = 2
  var minimumSegment: CGFloat = 5

  private var needleOverhang: CGFloat { position == nil ? 0 : 3 }

  var body: some View {
    Canvas { context, size in
      draw(in: size, context: &context)
    }
    .frame(height: height + needleOverhang * 2)
    .accessibilityElement()
    .accessibilityLabel(accessibilityText)
  }

  private func draw(in size: CGSize, context: inout GraphicsContext) {
    let widths = StripLayout.widths(
      for: blocks.map(\.duration), in: size.width, spacing: spacing, minimum: minimumSegment)
    let radius = min(height / 2, 3)
    var x: CGFloat = 0
    var needleX: CGFloat?
    for (index, block) in blocks.enumerated() {
      let width = widths[index]
      let rect = CGRect(x: x, y: needleOverhang, width: width, height: height)
      let shape = Path(roundedRect: rect, cornerRadius: radius)
      if let position {
        if index < position.blockIndex {
          KindPaint.fill(shape, in: rect, kind: block.kind, emphasis: .muted, context: &context)
        } else if index > position.blockIndex {
          KindPaint.fill(shape, in: rect, kind: block.kind, emphasis: .faint, context: &context)
        } else {
          let progress = min(max(position.progress, 0), 1)
          KindPaint.fill(shape, in: rect, kind: block.kind, emphasis: .faint, context: &context)
          var done = context
          let doneRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width * progress, height: rect.height)
          done.clip(to: Path(doneRect))
          KindPaint.fill(shape, in: rect, kind: block.kind, emphasis: .full, context: &done)
          needleX = rect.minX + rect.width * progress
        }
      } else {
        KindPaint.fill(shape, in: rect, kind: block.kind, emphasis: .full, context: &context)
      }
      x += width + spacing
    }
    if let needleX {
      let clamped = min(max(needleX, 1), size.width - 1)
      let needle = Path(roundedRect: CGRect(x: clamped - 1, y: 0, width: 2, height: size.height), cornerRadius: 1)
      context.fill(needle, with: .color(.primary))
    }
  }

  private var accessibilityText: String {
    let shape = blocks.map { "\($0.name) \(DurationFormat.compact($0.duration))" }.joined(separator: ", ")
    guard let position else { return shape }
    return "Block \(position.blockIndex + 1) of \(blocks.count): \(shape)"
  }
}
