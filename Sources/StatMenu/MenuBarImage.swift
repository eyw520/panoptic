import AppKit

enum MenuBarChart: Sendable {
  case area([Double])
  case mirrored(above: [Double], below: [Double])
  case bar(Double)
}

struct MenuBarItem: Sendable {
  var caption: String
  var chart: MenuBarChart?
  var values: [String] = []
  var widestValue = ""
}

// Every width comes from the configuration, never from the current reading, so the status item keeps its size as figures change.
enum MenuBarImage {
  static let samples = 30

  private static let height: CGFloat = 18
  private static let chartSize = CGSize(width: 30, height: 16)
  private static let itemGap: CGFloat = 10
  private static let partGap: CGFloat = 3

  static func render(_ items: [MenuBarItem]) -> NSImage {
    let widths = items.map(width(of:))
    let total = widths.reduce(0, +) + itemGap * CGFloat(max(items.count - 1, 0))
    let image = NSImage(size: NSSize(width: max(total, 1), height: height), flipped: false) { _ in
      var x: CGFloat = 0
      for (item, width) in zip(items, widths) {
        draw(item, at: x)
        x += width + itemGap
      }
      return true
    }
    image.isTemplate = true
    return image
  }

  private static var captionAttributes: [NSAttributedString.Key: Any] {
    [.font: NSFont.systemFont(ofSize: 8, weight: .semibold), .foregroundColor: NSColor.black]
  }

  private static func valueAttributes(lines: Int) -> [NSAttributedString.Key: Any] {
    let font = NSFont.monospacedDigitSystemFont(ofSize: lines > 1 ? 7.5 : 10, weight: .medium)
    return [.font: font, .foregroundColor: NSColor.black]
  }

  private static func textWidth(_ text: String, _ attributes: [NSAttributedString.Key: Any]) -> CGFloat {
    ceil((text as NSString).size(withAttributes: attributes).width)
  }

  private static func valueSlot(of item: MenuBarItem) -> CGFloat {
    item.values.isEmpty ? 0 : textWidth(item.widestValue, valueAttributes(lines: item.values.count))
  }

  private static func width(of item: MenuBarItem) -> CGFloat {
    var width = textWidth(item.caption, captionAttributes)
    if item.chart != nil { width += partGap + chartSize.width }
    if !item.values.isEmpty { width += partGap + valueSlot(of: item) }
    return width
  }

  private static func draw(_ item: MenuBarItem, at origin: CGFloat) {
    var x = origin
    let caption = item.caption as NSString
    let captionSize = caption.size(withAttributes: captionAttributes)
    caption.draw(at: NSPoint(x: x, y: (height - captionSize.height) / 2), withAttributes: captionAttributes)
    x += ceil(captionSize.width)

    if let chart = item.chart {
      x += partGap
      draw(
        chart, in: NSRect(x: x, y: (height - chartSize.height) / 2, width: chartSize.width, height: chartSize.height))
      x += chartSize.width
    }

    guard !item.values.isEmpty else { return }
    x += partGap
    let attributes = valueAttributes(lines: item.values.count)
    let slot = valueSlot(of: item)
    let lineHeight = height / CGFloat(item.values.count)
    for (index, value) in item.values.enumerated() {
      let size = (value as NSString).size(withAttributes: attributes)
      let lineBottom = height - lineHeight * CGFloat(index + 1)
      let point = NSPoint(x: x + slot - size.width, y: lineBottom + (lineHeight - size.height) / 2)
      (value as NSString).draw(at: point, withAttributes: attributes)
    }
  }

  private static func draw(_ chart: MenuBarChart, in rect: NSRect) {
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSBezierPath(roundedRect: rect, xRadius: 2.5, yRadius: 2.5).addClip()
    NSColor.black.withAlphaComponent(0.18).setFill()
    rect.fill()
    NSColor.black.withAlphaComponent(0.9).setFill()

    switch chart {
    case .area(let values):
      fill(values, ceiling: 1, from: rect.minY, height: rect.height, in: rect)
    case .mirrored(let above, let below):
      let ceiling = max(above.suffix(samples).max() ?? 0, below.suffix(samples).max() ?? 0)
      fill(above, ceiling: ceiling, from: rect.midY, height: rect.height / 2, in: rect)
      fill(below, ceiling: ceiling, from: rect.midY, height: -rect.height / 2, in: rect)
      NSRect(x: rect.minX, y: rect.midY - 0.25, width: rect.width, height: 0.5).fill()
    case .bar(let fraction):
      let filled = rect.width * CGFloat(min(max(fraction, 0), 1))
      NSRect(x: rect.minX, y: rect.minY, width: filled, height: rect.height).fill()
    }
  }

  // The newest sample sits on the right edge and older ones step left, so a short history grows in from the right.
  private static func fill(_ values: [Double], ceiling: Double, from base: CGFloat, height: CGFloat, in rect: NSRect) {
    let recent = Array(values.suffix(samples))
    guard recent.count > 1, ceiling > 0 else { return }
    let step = rect.width / CGFloat(samples - 1)
    let path = NSBezierPath()
    let firstX = rect.maxX - step * CGFloat(recent.count - 1)
    path.move(to: NSPoint(x: firstX, y: base))
    for (index, value) in recent.enumerated() {
      let fraction = CGFloat(min(max(value / ceiling, 0), 1))
      path.line(to: NSPoint(x: firstX + step * CGFloat(index), y: base + height * fraction))
    }
    path.line(to: NSPoint(x: rect.maxX, y: base))
    path.close()
    path.fill()
  }
}
