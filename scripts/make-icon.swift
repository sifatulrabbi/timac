import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
  FileHandle.standardError.write("usage: make-icon.swift <output.iconset>\n".data(using: .utf8)!)
  exit(64)
}
let iconset = URL(fileURLWithPath: arguments[1])
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
  CGColor(
    srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
    green: CGFloat((hex >> 8) & 0xFF) / 255,
    blue: CGFloat(hex & 0xFF) / 255,
    alpha: alpha
  )
}

func drawIcon(in context: CGContext, side: CGFloat) {
  let scale = side / 1024
  context.scaleBy(x: scale, y: scale)

  let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
  let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

  context.saveGState()
  context.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(0x000000, alpha: 0.35))
  context.addPath(tilePath)
  context.setFillColor(color(0x1B1F4A))
  context.fillPath()
  context.restoreGState()

  context.saveGState()
  context.addPath(tilePath)
  context.clip()
  let background = CGGradient(
    colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
    colors: [color(0x2C3274), color(0x151839)] as CFArray,
    locations: [0, 1]
  )!
  context.drawLinearGradient(background, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

  let center = CGPoint(x: 512, y: 512)
  let radius: CGFloat = 268
  let progress: CGFloat = 0.68
  let start = CGFloat.pi / 2
  let end = start - 2 * .pi * progress

  context.saveGState()
  let rest = CGMutablePath()
  rest.move(to: center)
  rest.addArc(center: center, radius: radius, startAngle: end, endAngle: start - 2 * .pi, clockwise: true)
  rest.closeSubpath()
  context.addPath(rest)
  context.clip()
  context.setStrokeColor(color(0x9AA8FF, alpha: 0.85))
  context.setLineWidth(16)
  var offset: CGFloat = -1024
  while offset < 1024 {
    context.move(to: CGPoint(x: offset, y: 0))
    context.addLine(to: CGPoint(x: offset + 1024, y: 1024))
    offset += 44
  }
  context.strokePath()
  context.restoreGState()

  let focus = CGMutablePath()
  focus.move(to: center)
  focus.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: true)
  focus.closeSubpath()
  context.addPath(focus)
  context.setFillColor(color(0xF2B84B))
  context.fillPath()

  context.setStrokeColor(color(0xFFF4DC))
  context.setLineWidth(22)
  context.setLineCap(.round)
  context.move(to: center)
  context.addLine(to: CGPoint(x: center.x + cos(end) * (radius + 46), y: center.y + sin(end) * (radius + 46)))
  context.strokePath()
  context.setFillColor(color(0xFFF4DC))
  context.fillEllipse(in: CGRect(x: center.x - 26, y: center.y - 26, width: 52, height: 52))
  context.restoreGState()
}

func png(side: Int) -> Data {
  let space = CGColorSpace(name: CGColorSpace.sRGB)!
  let context = CGContext(
    data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
  )!
  drawIcon(in: context, side: CGFloat(side))
  let image = context.makeImage()!
  return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
}

for points in [16, 32, 128, 256, 512] {
  try png(side: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
  try png(side: points * 2).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
