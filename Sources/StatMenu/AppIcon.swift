import AppKit

// The icon is drawn at build time instead of stored as artwork, so the bundle's icon and its source cannot drift apart.
enum AppIcon {
  private static let gauges: [(level: CGFloat, color: NSColor)] = [
    (0.45, NSColor(srgbRed: 0.04, green: 0.52, blue: 1.00, alpha: 1)),
    (0.80, NSColor(srgbRed: 0.75, green: 0.35, blue: 0.95, alpha: 1)),
    (0.60, NSColor(srgbRed: 0.19, green: 0.82, blue: 0.35, alpha: 1)),
    (0.30, NSColor(srgbRed: 1.00, green: 0.62, blue: 0.04, alpha: 1)),
    (0.95, NSColor(srgbRed: 0.25, green: 0.78, blue: 0.88, alpha: 1)),
  ]

  // An icon set holds each point size at one and two pixels per point, under the names the icon compiler expects.
  static func writeIconSet(to directory: String) {
    let folder = URL(fileURLWithPath: directory, isDirectory: true)
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for points in [16, 32, 128, 256, 512] {
      for scale in [1, 2] {
        let suffix = scale == 2 ? "@2x" : ""
        let url = folder.appending(path: "icon_\(points)x\(points)\(suffix).png")
        try? png(pixels: points * scale)?.write(to: url)
      }
    }
  }

  private static func png(pixels: Int) -> Data? {
    guard
      let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
      let context = NSGraphicsContext(bitmapImageRep: bitmap)
    else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])
  }

  // The tile leaves the margin the system's own icons leave, so it sits at the same size beside them.
  private static func draw(in canvas: NSRect) {
    let tile = canvas.insetBy(dx: canvas.width * 0.1, dy: canvas.height * 0.1)
    let shape = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)
    NSGradient(starting: NSColor(white: 0.22, alpha: 1), ending: NSColor(white: 0.08, alpha: 1))?
      .draw(in: shape, angle: -90)

    let area = tile.insetBy(dx: tile.width * 0.17, dy: tile.height * 0.2)
    let width = area.width * 0.13
    let gap = (area.width - width * CGFloat(gauges.count)) / CGFloat(gauges.count - 1)
    for (index, gauge) in gauges.enumerated() {
      let track = NSRect(x: area.minX + CGFloat(index) * (width + gap), y: area.minY, width: width, height: area.height)
      NSGraphicsContext.saveGraphicsState()
      NSBezierPath(roundedRect: track, xRadius: width * 0.32, yRadius: width * 0.32).addClip()
      NSColor.white.withAlphaComponent(0.14).setFill()
      track.fill()
      gauge.color.setFill()
      NSRect(x: track.minX, y: track.minY, width: width, height: track.height * gauge.level).fill()
      NSGraphicsContext.restoreGraphicsState()
    }
  }
}
