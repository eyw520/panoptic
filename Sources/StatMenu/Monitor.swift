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
  private(set) var processes: [ProcessRow] = []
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

  var menuBarText: String {
    settings.config.modules
      .filter(\.showInMenuBar)
      .map { menuBarText(for: $0.id) }
      .joined(separator: "  ")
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

  private func menuBarText(for module: ModuleID) -> String {
    switch module {
    case .cpu: "CPU \(headline(for: .cpu))"
    case .memory: "MEM \(headline(for: .memory))"
    case .disk: "DSK \(headline(for: .disk))"
    case .storage: "SSD \(headline(for: .storage))"
    case .network:
      "↓\(formatRate(snapshot.network.downRate, units: units)) ↑\(formatRate(snapshot.network.upRate, units: units))"
    }
  }

  private func tick() {
    snapshot = sampler.sample()
    record(.cpuBusy, snapshot.cpu.total.busy)
    record(.memoryUsed, snapshot.memory.usedFraction)
    record(.diskRead, snapshot.disk.readRate)
    record(.diskWrite, snapshot.disk.writeRate)
    record(.networkDown, snapshot.network.downRate)
    record(.networkUp, snapshot.network.upRate)
    refreshProcesses()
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
    guard processInterest > 0, settings.config.topProcessCount > 0, NSApp.keyWindow != nil, !readingProcesses
    else { return }
    readingProcesses = true
    Task {
      processes = await ProcessReader.read()
      readingProcesses = false
    }
  }
}
