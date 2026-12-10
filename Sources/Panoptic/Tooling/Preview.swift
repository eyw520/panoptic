import AppKit
import PanopticCore
import SwiftUI

// Renders every pane page and the menu bar image to PNG files, for checking layout where the screen cannot be captured.
// Native controls (toggles, pickers, steppers) draw as placeholders: the renderer has no window to host them.
@MainActor
func renderPreview(to directory: String) {
  let folder = URL(fileURLWithPath: directory, isDirectory: true)
  try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  let settings = SettingsStore(url: folder.appending(path: "config.json"))
  settings.config = .default
  let monitor = Monitor(settings: settings)
  let loginItem = LoginItem()

  monitor.processInterest = 1
  monitor.trafficInterest = 1
  for _ in 0..<24 {
    RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    monitor.tick(paneIsOpen: true)
  }

  var pages: [(String, Route, SettingsTab)] = [("overview", .overview, .modules)]
  pages += ModuleID.allCases.map { ("detail-\($0.rawValue)", .detail($0), .modules) }
  pages += SettingsTab.allCases.map { ("settings-\($0.rawValue.lowercased())", .settings, $0) }
  for (name, route, tab) in pages {
    let navigator = Navigator(route: route)
    navigator.settingsTab = tab
    let page = PaneView()
      .environment(monitor)
      .environment(settings)
      .environment(navigator)
      .environment(loginItem)
      .background(Color(nsColor: .windowBackgroundColor))
    let renderer = ImageRenderer(content: page)
    renderer.scale = 2
    if let image = renderer.nsImage { write(image, scale: 1, to: folder.appending(path: "\(name).png")) }
  }

  var charts = MenuBarSettings.default
  charts.layout = .charts
  var bars = charts
  bars.chartStyle = .bars
  bars.showCaptions = false
  var compact = MenuBarSettings.default
  compact.layout = .compact
  var bare = MenuBarSettings.default
  bare.showCaptions = false
  let variants: [(String, MenuBarSettings, Bool)] = [
    ("menubar-dense", .default, false), ("menubar-dense-values", .default, true),
    ("menubar-dense-bare", bare, false), ("menubar-dense-bare-values", bare, true), ("menubar-charts", charts, false),
    ("menubar-values", charts, true), ("menubar-bars", bars, false), ("menubar-compact", compact, false),
  ]
  for (name, menuBar, withValues) in variants {
    settings.config.menuBar = menuBar
    for index in settings.config.modules.indices { settings.config.modules[index].showValue = withValues }
    if let image = monitor.menuBarImage { write(image, scale: 4, to: folder.appending(path: "\(name).png")) }
  }
  settings.config = .default
  for index in settings.config.modules.indices { settings.config.modules[index].showValue = true }
  if let image = monitor.menuBarImage {
    write(
      image.tinted(.white), scale: 4, backdrop: NSColor(white: 0.22, alpha: 1),
      to: folder.appending(path: "menubar-dense-dark.png"))
  }
  monitor.saveHistory()
  let stored = HistoryStore.load(from: folder.appending(path: "history.plist"))
  let points = stored.values(series: Series.cpuBusy.rawValue, range: .hour, now: Date()).count
  print("Wrote previews to \(folder.path); history file holds \(points) CPU minute(s)")
}

extension NSImage {
  // The menu bar recolours a template image; a preview has to do the same to show it on a dark bar.
  fileprivate func tinted(_ color: NSColor) -> NSImage {
    NSImage(size: size, flipped: false) { rect in
      self.draw(in: rect)
      color.setFill()
      rect.fill(using: .sourceIn)
      return true
    }
  }
}

@MainActor
private func write(
  _ image: NSImage, scale: CGFloat, backdrop: NSColor = NSColor(white: 0.86, alpha: 1), to url: URL
) {
  let margin: CGFloat = scale > 1 ? 16 : 0
  let width = Int(image.size.width * scale + margin * 2)
  let height = Int(image.size.height * scale + margin * 2)
  guard
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
    let context = NSGraphicsContext(bitmapImageRep: bitmap)
  else { return }
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  backdrop.setFill()
  NSRect(x: 0, y: 0, width: width, height: height).fill()
  image.draw(
    in: NSRect(x: margin, y: margin, width: image.size.width * scale, height: image.size.height * scale))
  NSGraphicsContext.restoreGraphicsState()
  try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
}
