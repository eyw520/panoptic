import AppKit
import StatMenuCore

enum MenuBarChart: Sendable {
  case area([Double])
  case mirrored(above: [Double], below: [Double])
  case bar(Double)
}

struct MenuBarItem: Sendable {
  var caption: String
  var letter: String
  var form: MenuBarForm = .chart
  var chart: MenuBarChart?
  var level: Double = 0
  var values: [String] = []
  var widestValue = ""
  var figure = ""
  var widestFigure = ""
}

// Every width comes from the configuration, never from the current reading, so the status item keeps its size as figures change.
struct MenuBarImage: Sendable {
  var settings: MenuBarSettings

  private let height: CGFloat = 18
  private let chartHeight: CGFloat = 16
  private let itemGap: CGFloat = 10
  private let partGap: CGFloat = 3
  private let gaugeWidth: CGFloat = 5
  private let gaugeGap: CGFloat = 3
  private let barPitch: CGFloat = 3
  private let denseGap: CGFloat = 5
  private let denseChartWidth: CGFloat = 24
  private let denseGaugeWidth: CGFloat = 6
  private let denseTextGap: CGFloat = 2
  private let denseLabelHeight: CGFloat = 6

  private var chartWidth: CGFloat { CGFloat(settings.chartWidth) }

  private func samples(across width: CGFloat) -> Int {
    max(Int(settings.chartStyle == .bars ? width / barPitch : width), 2)
  }

  func render(_ items: [MenuBarItem]) -> NSImage {
    let image =
      switch settings.layout {
      case .dense: denseImage(items)
      case .charts: chartImage(items)
      case .compact: compactImage(items)
      }
    image.isTemplate = true
    return image
  }

  // Names and figures share one small row under bare charts, and slow readings shrink to a gauge with its text beside it, so the set stays a fraction of the chart layout's width.
  private func denseImage(_ items: [MenuBarItem]) -> NSImage {
    let widths = items.map(denseWidth(of:))
    let total = widths.reduce(0, +) + denseGap * CGFloat(max(items.count - 1, 0))
    let hasFigureRow = items.contains { $0.chart != nil && $0.form == .chart && !$0.figure.isEmpty }
    let hasRow = settings.showCaptions || hasFigureRow
    return NSImage(size: NSSize(width: max(total, 1), height: height), flipped: false) { _ in
      var x: CGFloat = 0
      for (item, width) in zip(items, widths) {
        drawDense(item, in: NSRect(x: x, y: 0, width: width, height: height), aboveRow: hasRow)
        x += width + denseGap
      }
      return true
    }
  }

  private func figureSlot(of item: MenuBarItem) -> CGFloat {
    item.figure.isEmpty ? 0 : textWidth(item.widestFigure, denseFigureAttributes)
  }

  private func denseName(of item: MenuBarItem) -> String? {
    guard settings.showCaptions else { return nil }
    return item.chart != nil && item.form == .gauge ? item.letter : item.caption
  }

  private func denseWidth(of item: MenuBarItem) -> CGFloat {
    let slot = figureSlot(of: item)
    let name = denseName(of: item).map { textWidth($0, denseLabelAttributes) } ?? 0
    guard item.chart != nil else { return max(name, slot) }
    if item.form == .gauge {
      return denseGaugeWidth + (slot > 0 ? denseTextGap + max(name, slot) : 0)
    }
    return max(denseChartWidth, name + slot + (name > 0 && slot > 0 ? denseTextGap + 1 : 0))
  }

  private func drawDense(_ item: MenuBarItem, in slot: NSRect, aboveRow hasRow: Bool) {
    let name = denseName(of: item)
    let full = NSRect(x: slot.minX, y: (height - chartHeight) / 2, width: slot.width, height: chartHeight)
    guard let chart = item.chart else {
      drawStack(name: name, figure: item.figure, in: full)
      return
    }
    let lift = hasRow ? denseLabelHeight + 1 : full.minY
    let raised = NSRect(x: slot.minX, y: lift, width: slot.width, height: hasRow ? height - lift : chartHeight)
    let row = NSRect(x: slot.minX, y: 0, width: slot.width, height: denseLabelHeight)

    if item.form == .gauge, !item.figure.isEmpty {
      drawGauge(item.level, in: NSRect(x: full.minX, y: full.minY, width: denseGaugeWidth, height: full.height))
      let inset = denseGaugeWidth + denseTextGap
      drawStack(name: name, figure: item.figure, in: full.insetBy(dx: inset / 2, dy: 0).offsetBy(dx: inset / 2, dy: 0))
    } else if item.form == .gauge {
      drawGauge(item.level, in: settings.showCaptions ? raised : full)
      if let name { drawText(name, denseLabelAttributes, in: row, align: 0.5) }
    } else {
      draw(chart, in: raised, plate: false)
      if let name { drawText(name, denseLabelAttributes, in: row, align: item.figure.isEmpty ? 0.5 : 0) }
      if !item.figure.isEmpty { drawText(item.figure, denseFigureAttributes, in: row, align: 1) }
    }
  }

  private func drawStack(name: String?, figure: String, in rect: NSRect) {
    guard let name else {
      drawText(figure, denseFigureAttributes, in: rect, align: 1)
      return
    }
    let half = rect.height / 2
    drawText(
      name, denseLabelAttributes, in: NSRect(x: rect.minX, y: rect.midY, width: rect.width, height: half), align: 0)
    drawText(
      figure, denseFigureAttributes, in: NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: half), align: 1)
  }

  private func drawText(_ text: String, _ attributes: [NSAttributedString.Key: Any], in rect: NSRect, align: CGFloat) {
    let size = (text as NSString).size(withAttributes: attributes)
    let point = NSPoint(x: rect.minX + (rect.width - size.width) * align, y: rect.midY - size.height / 2)
    (text as NSString).draw(at: point, withAttributes: attributes)
  }

  private func drawGauge(_ level: Double, in track: NSRect) {
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: track, xRadius: 1.5, yRadius: 1.5).addClip()
    NSColor.black.withAlphaComponent(0.25).setFill()
    track.fill()
    NSColor.black.withAlphaComponent(0.9).setFill()
    let filled = track.height * CGFloat(min(max(level, 0), 1))
    NSRect(x: track.minX, y: track.minY, width: track.width, height: filled).fill()
    NSGraphicsContext.restoreGraphicsState()
  }

  private var denseLabelAttributes: [NSAttributedString.Key: Any] {
    [.font: NSFont.systemFont(ofSize: 6, weight: .bold), .foregroundColor: NSColor.black]
  }

  private var denseFigureAttributes: [NSAttributedString.Key: Any] {
    let font = NSFont.monospacedDigitSystemFont(ofSize: 6, weight: .medium)
    return [.font: font, .foregroundColor: NSColor.black.withAlphaComponent(0.75)]
  }

  private func chartImage(_ items: [MenuBarItem]) -> NSImage {
    let widths = items.map(width(of:))
    let total = widths.reduce(0, +) + itemGap * CGFloat(max(items.count - 1, 0))
    return NSImage(size: NSSize(width: max(total, 1), height: height), flipped: false) { _ in
      var x: CGFloat = 0
      for (item, width) in zip(items, widths) {
        draw(item, at: x)
        x += width + itemGap
      }
      return true
    }
  }

  // One thin level gauge per module: the whole set fits in the space a single chart takes.
  private func compactImage(_ items: [MenuBarItem]) -> NSImage {
    let total = gaugeWidth * CGFloat(items.count) + gaugeGap * CGFloat(max(items.count - 1, 0))
    return NSImage(size: NSSize(width: max(total, 1), height: height), flipped: false) { _ in
      for (index, item) in items.enumerated() {
        let x = CGFloat(index) * (gaugeWidth + gaugeGap)
        drawGauge(item.level, in: NSRect(x: x, y: (height - chartHeight) / 2, width: gaugeWidth, height: chartHeight))
      }
      return true
    }
  }

  private var captionAttributes: [NSAttributedString.Key: Any] {
    [.font: NSFont.systemFont(ofSize: 8, weight: .semibold), .foregroundColor: NSColor.black]
  }

  private func valueAttributes(lines: Int) -> [NSAttributedString.Key: Any] {
    let font = NSFont.monospacedDigitSystemFont(ofSize: lines > 1 ? 7.5 : 10, weight: .medium)
    return [.font: font, .foregroundColor: NSColor.black]
  }

  private func textWidth(_ text: String, _ attributes: [NSAttributedString.Key: Any]) -> CGFloat {
    ceil((text as NSString).size(withAttributes: attributes).width)
  }

  private func valueSlot(of item: MenuBarItem) -> CGFloat {
    item.values.isEmpty ? 0 : textWidth(item.widestValue, valueAttributes(lines: item.values.count))
  }

  private func parts(of item: MenuBarItem) -> [CGFloat] {
    var parts: [CGFloat] = []
    if settings.showCaptions { parts.append(textWidth(item.caption, captionAttributes)) }
    if item.chart != nil { parts.append(chartWidth) }
    if !item.values.isEmpty { parts.append(valueSlot(of: item)) }
    return parts
  }

  private func width(of item: MenuBarItem) -> CGFloat {
    let parts = parts(of: item)
    return parts.reduce(0, +) + partGap * CGFloat(max(parts.count - 1, 0))
  }

  private func draw(_ item: MenuBarItem, at origin: CGFloat) {
    var x = origin
    if settings.showCaptions {
      let caption = item.caption as NSString
      let size = caption.size(withAttributes: captionAttributes)
      caption.draw(at: NSPoint(x: x, y: (height - size.height) / 2), withAttributes: captionAttributes)
      x += ceil(size.width) + partGap
    }

    if let chart = item.chart {
      draw(chart, in: NSRect(x: x, y: (height - chartHeight) / 2, width: chartWidth, height: chartHeight))
      x += chartWidth + partGap
    }
    drawValues(of: item, at: x)
  }

  private func drawValues(of item: MenuBarItem, at x: CGFloat) {
    guard !item.values.isEmpty else { return }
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

  // Without its plate a quiet history chart would vanish, so it keeps a faint floor; a bar always needs its track to show how full it is.
  private func draw(_ chart: MenuBarChart, in rect: NSRect, plate: Bool = true) {
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    var needsPlate = plate
    if case .bar = chart { needsPlate = true }
    if needsPlate {
      NSBezierPath(roundedRect: rect, xRadius: 2.5, yRadius: 2.5).addClip()
      NSColor.black.withAlphaComponent(0.18).setFill()
      rect.fill()
    } else {
      rect.clip()
      if case .area = chart {
        NSColor.black.withAlphaComponent(0.45).setFill()
        NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: 0.5).fill()
      }
    }
    NSColor.black.withAlphaComponent(0.9).setFill()

    switch chart {
    case .area(let values):
      fill(values, ceiling: 1, from: rect.minY, height: rect.height, in: rect)
    case .mirrored(let above, let below):
      let samples = samples(across: rect.width)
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
  private func fill(_ values: [Double], ceiling: Double, from base: CGFloat, height: CGFloat, in rect: NSRect) {
    let samples = samples(across: rect.width)
    let recent = Array(values.suffix(samples))
    guard recent.count > 1, ceiling > 0 else { return }
    func extent(_ value: Double) -> CGFloat { height * CGFloat(min(max(value / ceiling, 0), 1)) }

    if settings.chartStyle == .bars {
      for (index, value) in recent.reversed().enumerated() {
        let x = rect.maxX - barPitch * CGFloat(index + 1) + 0.5
        let bar = NSRect(x: x, y: base, width: barPitch - 1, height: extent(value))
        bar.standardized.fill()
      }
      return
    }

    let step = rect.width / CGFloat(samples - 1)
    let path = NSBezierPath()
    let firstX = rect.maxX - step * CGFloat(recent.count - 1)
    path.move(to: NSPoint(x: firstX, y: base))
    for (index, value) in recent.enumerated() {
      path.line(to: NSPoint(x: firstX + step * CGFloat(index), y: base + extent(value)))
    }
    path.line(to: NSPoint(x: rect.maxX, y: base))
    path.close()
    path.fill()
  }
}
