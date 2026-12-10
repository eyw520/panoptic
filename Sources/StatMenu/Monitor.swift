import AppKit
import Observation
import StatMenuCore
import SwiftUI

@MainActor
@Observable
final class SettingsStore {
  let url: URL
  var config: Config {
    didSet {
      guard config != oldValue else { return }
      try? ConfigFile.save(config, to: url)
    }
  }

  init(url: URL = ConfigFile.defaultURL) {
    self.url = url
    config = ConfigFile.load(from: url)
  }

  func reload() {
    config = ConfigFile.load(from: url)
  }
}

enum Series: String, Hashable {
  case cpuBusy, gpuBusy, memoryUsed, diskRead, diskWrite, networkDown, networkUp, batteryLevel
}

@MainActor
@Observable
final class Monitor {
  let settings: SettingsStore
  private(set) var snapshot: Snapshot
  private(set) var history: [Series: [Double]] = [:]
  private(set) var processes: [ProcessGroup] = []
  var processInterest = 0
  var trafficInterest = 0
  var chartRange: HistoryRange = .live

  @ObservationIgnored private var alertEngine = AlertEngine()
  @ObservationIgnored private var store: HistoryStore
  @ObservationIgnored private let storeURL: URL
  @ObservationIgnored private var storeSavedAt = ProcessInfo.processInfo.systemUptime

  @ObservationIgnored private let sampler: SystemSampler
  @ObservationIgnored private var loop: Task<Void, Never>?
  @ObservationIgnored private var readingProcesses = false
  @ObservationIgnored private let processSampler = ProcessSampler()

  init(settings: SettingsStore) {
    let sampler = SystemSampler()
    self.settings = settings
    self.sampler = sampler
    snapshot = sampler.sample()
    storeURL = settings.url.deletingLastPathComponent().appending(path: "history.plist")
    store = HistoryStore.load(from: storeURL)
    loop = Task { [weak self] in
      while !Task.isCancelled {
        guard let seconds = self?.settings.config.refreshSeconds else { return }
        try? await Task.sleep(for: .seconds(seconds))
        self?.tick()
      }
    }
    NotificationCenter.default.addObserver(
      forName: NSApplication.willTerminateNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.saveHistory() }
    }
  }

  func saveHistory() {
    try? store.save(to: storeURL)
    storeSavedAt = ProcessInfo.processInfo.systemUptime
  }

  // Detail charts follow the range picker; the overview and the menu bar always show the live samples.
  func chartValues(_ series: Series) -> [Double] {
    chartRange == .live
      ? values(series)
      : store.values(series: series.rawValue, range: chartRange, now: Date())
  }

  var units: ByteUnits { settings.config.byteUnits }

  func tint(_ module: ModuleID) -> Color {
    settings.config.modules.first { $0.id == module }?.color ?? module.defaultTint.color
  }

  var menuBarImage: NSImage? {
    let items = menuBarItems
    return items.isEmpty ? nil : MenuBarImage(settings: settings.config.menuBar).render(items)
  }

  var menuBarItems: [MenuBarItem] {
    settings.config.modules
      .filter { ($0.showInMenuBar || $0.showValue) && isAvailable($0.id) }
      .map { menuBarItem(for: $0) }
  }

  // A desktop has no battery and some machines report no GPU statistics; those modules stay out of sight rather than empty.
  func isAvailable(_ module: ModuleID) -> Bool {
    switch module {
    case .gpu: snapshot.gpu != nil
    case .battery: snapshot.battery != nil
    default: true
    }
  }

  var batterySummary: String {
    guard let battery = snapshot.battery else { return "–" }
    var parts = [formatPercent(battery.level)]
    if battery.isCharging {
      parts.append("charging")
    } else if battery.isPluggedIn {
      parts.append("plugged in")
    }
    if let minutes = battery.minutesRemaining {
      parts.append(String(format: "%d:%02d", minutes / 60, minutes % 60))
    }
    return parts.joined(separator: " · ")
  }

  func values(_ series: Series) -> [Double] {
    history[series] ?? []
  }

  func headline(for module: ModuleID) -> String {
    switch module {
    case .cpu: formatPercent(snapshot.cpu.total.busy)
    case .gpu: formatPercent(snapshot.gpu?.utilization ?? 0)
    case .battery: batterySummary
    case .memory: formatPercent(snapshot.memory.usedFraction)
    case .disk: formatRate(snapshot.disk.readRate + snapshot.disk.writeRate, units: units)
    case .storage: snapshot.bootVolume.map { formatPercent($0.usedFraction) } ?? "–"
    case .network:
      "↓ \(formatRate(snapshot.network.downRate, units: units))  ↑ \(formatRate(snapshot.network.upRate, units: units))"
    }
  }

  private func menuBarItem(for module: ModuleSettings) -> MenuBarItem {
    let widestRate = units == .binary ? "1023K" : "999K"
    var item: MenuBarItem
    switch module.id {
    case .cpu:
      item = MenuBarItem(caption: "CPU", letter: "C", chart: .area(values(.cpuBusy)))
      item.values = [formatPercent(snapshot.cpu.total.busy)]
      item.widestValue = "100%"
    case .gpu:
      item = MenuBarItem(caption: "GPU", letter: "G", chart: .area(values(.gpuBusy)))
      item.values = [formatPercent(snapshot.gpu?.utilization ?? 0)]
      item.widestValue = "100%"
    case .battery:
      item = MenuBarItem(caption: "BAT", letter: "B", chart: .bar(snapshot.battery?.level ?? 0))
      item.values = [formatPercent(snapshot.battery?.level ?? 0)]
      item.widestValue = "100%"
    case .memory:
      item = MenuBarItem(caption: "MEM", letter: "M", chart: .area(values(.memoryUsed)))
      item.values = [formatPercent(snapshot.memory.usedFraction)]
      item.widestValue = "100%"
    case .disk:
      let chart = MenuBarChart.mirrored(above: values(.diskWrite), below: values(.diskRead))
      item = MenuBarItem(caption: "I/O", letter: "D", chart: chart)
      item.values = [
        "W " + formatCompactBytes(snapshot.disk.writeRate, units: units),
        "R " + formatCompactBytes(snapshot.disk.readRate, units: units),
      ]
      item.widestValue = "W " + widestRate
      let isWriting = snapshot.disk.writeRate >= snapshot.disk.readRate
      let busier = max(snapshot.disk.writeRate, snapshot.disk.readRate)
      item.figure = (isWriting ? "W" : "R") + formatCompactBytes(busier, units: units)
      item.widestFigure = "W" + widestRate
    case .storage:
      item = MenuBarItem(caption: "SSD", letter: "S", chart: .bar(snapshot.bootVolume?.usedFraction ?? 0))
      item.values = [snapshot.bootVolume.map { formatPercent($0.usedFraction) } ?? "–"]
      item.widestValue = "100%"
    case .network:
      let chart = MenuBarChart.mirrored(above: values(.networkUp), below: values(.networkDown))
      item = MenuBarItem(caption: "NET", letter: "N", chart: chart)
      item.values = [
        "↑ " + formatCompactBytes(snapshot.network.upRate, units: units),
        "↓ " + formatCompactBytes(snapshot.network.downRate, units: units),
      ]
      item.widestValue = "↑ " + widestRate
      let isSending = snapshot.network.upRate > snapshot.network.downRate
      let busier = max(snapshot.network.upRate, snapshot.network.downRate)
      item.figure = (isSending ? "↑" : "↓") + formatCompactBytes(busier, units: units)
      item.widestFigure = "↑" + widestRate
    }
    if item.figure.isEmpty {
      item.figure = item.values.first ?? ""
      item.widestFigure = item.widestValue
    }
    item.level = level(of: module.id)
    item.form = module.resolvedMenuBarForm
    if !module.showInMenuBar { item.chart = nil }
    if !module.showValue {
      item.values = []
      item.figure = ""
    }
    return item
  }

  // Rates have no natural ceiling, so the compact gauge shows them against the busiest moment still in the live history.
  private func level(of module: ModuleID) -> Double {
    func relative(_ first: Series, _ second: Series) -> Double {
      let totals = zip(values(first), values(second)).map { $0 + $1 }
      guard let peak = totals.max(), peak > 0, let latest = totals.last else { return 0 }
      return latest / peak
    }
    switch module {
    case .cpu: return snapshot.cpu.total.busy
    case .gpu: return snapshot.gpu?.utilization ?? 0
    case .memory: return snapshot.memory.usedFraction
    case .storage: return snapshot.bootVolume?.usedFraction ?? 0
    case .battery: return snapshot.battery?.level ?? 0
    case .disk: return relative(.diskRead, .diskWrite)
    case .network: return relative(.networkDown, .networkUp)
    }
  }

  func tick(paneIsOpen: Bool = NSApp?.keyWindow != nil) {
    snapshot = sampler.sample()
    record(.cpuBusy, snapshot.cpu.total.busy)
    record(.memoryUsed, snapshot.memory.usedFraction)
    if let gpu = snapshot.gpu { record(.gpuBusy, gpu.utilization) }
    if let battery = snapshot.battery { record(.batteryLevel, battery.level) }
    record(.diskRead, snapshot.disk.readRate)
    record(.diskWrite, snapshot.disk.writeRate)
    record(.networkDown, snapshot.network.downRate)
    record(.networkUp, snapshot.network.upRate)
    checkAlerts()
    if NSApp != nil { HotKeyCenter.shared.apply(settings.config) }
    if paneIsOpen { refreshProcesses() }
    if ProcessInfo.processInfo.systemUptime - storeSavedAt > 300 { saveHistory() }
  }

  private func checkAlerts() {
    var readings: [AlertMetric: Double] = [
      .cpu: snapshot.cpu.total.busy * 100,
      .memory: snapshot.memory.usedFraction * 100,
    ]
    if let volume = snapshot.bootVolume { readings[.storage] = volume.usedFraction * 100 }
    if let battery = snapshot.battery, !battery.isPluggedIn { readings[.battery] = battery.level * 100 }

    let now = ProcessInfo.processInfo.systemUptime
    for rule in alertEngine.evaluate(settings.config.alerts, readings: readings, at: now) {
      let reading = Int((readings[rule.metric] ?? 0).rounded())
      Notifier.post(title: rule.summary, body: "\(rule.subject) is at \(reading)%.")
    }
  }

  private func record(_ series: Series, _ value: Double) {
    var values = history[series] ?? []
    values.append(value)
    let limit = settings.config.historySamples
    if values.count > limit { values.removeFirst(values.count - limit) }
    history[series] = values
    store.record(value, series: series.rawValue, at: Date())
  }

  // The pane only holds key focus while it is open, which is the one time the process list is on screen.
  private func refreshProcesses() {
    guard processInterest > 0, settings.config.topProcessCount > 0, !readingProcesses else { return }
    readingProcesses = true
    let includeNetwork = trafficInterest > 0
    Task {
      processes = await processSampler.read(includeNetwork: includeNetwork)
      readingProcesses = false
    }
  }
}
