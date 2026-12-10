import AppKit
import Observation
import StatMenuCore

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

enum Series: Hashable {
  case cpuBusy, memoryUsed, diskRead, diskWrite, networkDown, networkUp
}

@MainActor
@Observable
final class Monitor {
  let settings: SettingsStore
  private(set) var snapshot: Snapshot
  private(set) var history: [Series: [Double]] = [:]
  private(set) var processes: [ProcessGroup] = []
  var processInterest = 0

  @ObservationIgnored private let sampler: SystemSampler
  @ObservationIgnored private var loop: Task<Void, Never>?
  @ObservationIgnored private var readingProcesses = false

  init(settings: SettingsStore) {
    let sampler = SystemSampler()
    self.settings = settings
    self.sampler = sampler
    snapshot = sampler.sample()
    loop = Task { [weak self] in
      while !Task.isCancelled {
        guard let seconds = self?.settings.config.refreshSeconds else { return }
        try? await Task.sleep(for: .seconds(seconds))
        self?.tick()
      }
    }
  }

  var units: ByteUnits { settings.config.byteUnits }

  var menuBarItems: [MenuBarItem] {
    settings.config.modules
      .filter { $0.showInMenuBar || $0.showValue }
      .map { menuBarItem(for: $0) }
  }

  func values(_ series: Series) -> [Double] {
    history[series] ?? []
  }

  func headline(for module: ModuleID) -> String {
    switch module {
    case .cpu: formatPercent(snapshot.cpu.total.busy)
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
      item = MenuBarItem(caption: "CPU", chart: .area(values(.cpuBusy)))
      item.values = [formatPercent(snapshot.cpu.total.busy)]
      item.widestValue = "100%"
    case .memory:
      item = MenuBarItem(caption: "MEM", chart: .area(values(.memoryUsed)))
      item.values = [formatPercent(snapshot.memory.usedFraction)]
      item.widestValue = "100%"
    case .disk:
      item = MenuBarItem(caption: "I/O", chart: .mirrored(above: values(.diskWrite), below: values(.diskRead)))
      item.values = [
        "W " + formatCompactBytes(snapshot.disk.writeRate, units: units),
        "R " + formatCompactBytes(snapshot.disk.readRate, units: units),
      ]
      item.widestValue = "W " + widestRate
    case .storage:
      item = MenuBarItem(caption: "SSD", chart: .bar(snapshot.bootVolume?.usedFraction ?? 0))
      item.values = [snapshot.bootVolume.map { formatPercent($0.usedFraction) } ?? "–"]
      item.widestValue = "100%"
    case .network:
      item = MenuBarItem(caption: "NET", chart: .mirrored(above: values(.networkUp), below: values(.networkDown)))
      item.values = [
        "↑ " + formatCompactBytes(snapshot.network.upRate, units: units),
        "↓ " + formatCompactBytes(snapshot.network.downRate, units: units),
      ]
      item.widestValue = "↑ " + widestRate
    }
    if !module.showInMenuBar { item.chart = nil }
    if !module.showValue { item.values = [] }
    return item
  }

  func tick(paneIsOpen: Bool = NSApp?.keyWindow != nil) {
    snapshot = sampler.sample()
    record(.cpuBusy, snapshot.cpu.total.busy)
    record(.memoryUsed, snapshot.memory.usedFraction)
    record(.diskRead, snapshot.disk.readRate)
    record(.diskWrite, snapshot.disk.writeRate)
    record(.networkDown, snapshot.network.downRate)
    record(.networkUp, snapshot.network.upRate)
    if paneIsOpen { refreshProcesses() }
  }

  private func record(_ series: Series, _ value: Double) {
    var values = history[series] ?? []
    values.append(value)
    let limit = settings.config.historySamples
    if values.count > limit { values.removeFirst(values.count - limit) }
    history[series] = values
  }

  // The pane only holds key focus while it is open, which is the one time the process list is on screen.
  private func refreshProcesses() {
    guard processInterest > 0, settings.config.topProcessCount > 0, !readingProcesses else { return }
    readingProcesses = true
    Task {
      processes = await ProcessReader.read()
      readingProcesses = false
    }
  }
}
