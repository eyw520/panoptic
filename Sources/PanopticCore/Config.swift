public import Foundation

public enum ModuleID: String, Codable, CaseIterable, Sendable, Identifiable {
  case cpu, gpu, memory, disk, storage, network, battery

  public var id: String { rawValue }
}

public enum ByteUnits: String, Codable, CaseIterable, Sendable {
  case binary, decimal
}

public enum TintName: String, Codable, CaseIterable, Sendable, Identifiable {
  case blue, indigo, purple, pink, red, orange, yellow, green, mint, teal, gray

  public var id: String { rawValue }
}

public enum MenuBarLayout: String, Codable, CaseIterable, Sendable {
  case dense, charts, compact
}

public enum MenuBarForm: String, Codable, CaseIterable, Sendable {
  case chart, gauge
}

extension ModuleID {
  // A reading that moves in seconds earns a history chart; one that drifts over hours says everything with a level.
  public var defaultMenuBarForm: MenuBarForm {
    switch self {
    case .cpu, .gpu, .disk, .network: .chart
    case .memory, .storage, .battery: .gauge
    }
  }
}

public enum MenuBarChartStyle: String, Codable, CaseIterable, Sendable {
  case area, bars
}

public struct MenuBarSettings: Equatable, Sendable, Encodable {
  public var layout: MenuBarLayout
  public var chartStyle: MenuBarChartStyle
  public var chartWidth: Int
  public var showCaptions: Bool

  public static let chartWidthRange = 16...60
  public static let `default` = MenuBarSettings(layout: .dense, chartStyle: .area, chartWidth: 30, showCaptions: true)
}

extension MenuBarSettings: Decodable {
  public init(from decoder: any Decoder) throws {
    let fallback = MenuBarSettings.default
    let values = try decoder.container(keyedBy: CodingKeys.self)
    layout =
      (try values.decodeIfPresent(String.self, forKey: .layout)).flatMap(MenuBarLayout.init(rawValue:))
      ?? fallback.layout
    chartStyle =
      (try values.decodeIfPresent(String.self, forKey: .chartStyle)).flatMap(MenuBarChartStyle.init(rawValue:))
      ?? fallback.chartStyle
    let width = try values.decodeIfPresent(Int.self, forKey: .chartWidth) ?? fallback.chartWidth
    chartWidth = min(max(width, Self.chartWidthRange.lowerBound), Self.chartWidthRange.upperBound)
    showCaptions = try values.decodeIfPresent(Bool.self, forKey: .showCaptions) ?? fallback.showCaptions
  }
}

public struct ModuleSettings: Codable, Equatable, Sendable, Identifiable {
  public var id: ModuleID
  public var showInPane: Bool
  public var showInMenuBar: Bool
  public var showValue: Bool
  public var tint: TintName?
  public var menuBarForm: MenuBarForm?

  public var resolvedMenuBarForm: MenuBarForm { menuBarForm ?? id.defaultMenuBarForm }

  public init(id: ModuleID, showInPane: Bool = true, showInMenuBar: Bool = true, showValue: Bool = false) {
    self.id = id
    self.showInPane = showInPane
    self.showInMenuBar = showInMenuBar
    self.showValue = showValue
  }
}

public struct Config: Equatable, Sendable, Encodable {
  public var refreshSeconds: Double
  public var historySamples: Int
  public var topProcessCount: Int
  public var byteUnits: ByteUnits
  public var hotkeyEnabled: Bool
  public var hotkey: String
  public var menuBar: MenuBarSettings
  public var alerts: [AlertRule]
  public var modules: [ModuleSettings]

  public static let refreshRange = 0.5...60.0
  public static let historyRange = 10...600
  public static let topProcessRange = 0...20

  public static let `default` = Config(
    refreshSeconds: 2,
    historySamples: 60,
    topProcessCount: 5,
    byteUnits: .binary,
    hotkeyEnabled: false,
    hotkey: "ctrl+opt+cmd+s",
    menuBar: .default,
    alerts: AlertRule.defaults,
    modules: ModuleID.allCases.map { ModuleSettings(id: $0) }
  )
}

// A file written by another version, or edited by hand, keeps every value it does carry: missing keys take the default, unknown modules are dropped, absent modules are appended.
extension Config: Decodable {
  private struct StoredModule: Decodable {
    var id: String
    var showInPane: Bool?
    var showInMenuBar: Bool?
    var showValue: Bool?
    var tint: String?
    var menuBarForm: String?
  }

  public init(from decoder: any Decoder) throws {
    let fallback = Config.default
    let values = try decoder.container(keyedBy: CodingKeys.self)
    let refresh = try values.decodeIfPresent(Double.self, forKey: .refreshSeconds) ?? fallback.refreshSeconds
    let history = try values.decodeIfPresent(Int.self, forKey: .historySamples) ?? fallback.historySamples
    let top = try values.decodeIfPresent(Int.self, forKey: .topProcessCount) ?? fallback.topProcessCount
    refreshSeconds = min(max(refresh, Config.refreshRange.lowerBound), Config.refreshRange.upperBound)
    historySamples = min(max(history, Config.historyRange.lowerBound), Config.historyRange.upperBound)
    topProcessCount = min(max(top, Config.topProcessRange.lowerBound), Config.topProcessRange.upperBound)
    byteUnits =
      (try values.decodeIfPresent(String.self, forKey: .byteUnits)).flatMap(ByteUnits.init(rawValue:))
      ?? fallback.byteUnits

    hotkeyEnabled = try values.decodeIfPresent(Bool.self, forKey: .hotkeyEnabled) ?? fallback.hotkeyEnabled
    hotkey = try values.decodeIfPresent(String.self, forKey: .hotkey) ?? fallback.hotkey
    menuBar = try values.decodeIfPresent(MenuBarSettings.self, forKey: .menuBar) ?? fallback.menuBar
    alerts = AlertRule.resolve(try values.decodeIfPresent([StoredRule].self, forKey: .alerts) ?? [])

    let stored = try values.decodeIfPresent([StoredModule].self, forKey: .modules) ?? []
    var resolved: [ModuleSettings] = []
    for module in stored {
      guard let id = ModuleID(rawValue: module.id), !resolved.contains(where: { $0.id == id }) else { continue }
      var settings = ModuleSettings(
        id: id,
        showInPane: module.showInPane ?? true,
        showInMenuBar: module.showInMenuBar ?? true,
        showValue: module.showValue ?? false
      )
      settings.tint = module.tint.flatMap(TintName.init(rawValue:))
      settings.menuBarForm = module.menuBarForm.flatMap(MenuBarForm.init(rawValue:))
      resolved.append(settings)
    }
    for module in fallback.modules where !resolved.contains(where: { $0.id == module.id }) {
      resolved.append(module)
    }
    modules = resolved
  }
}

public enum ConfigFile {
  public static var defaultURL: URL {
    URL.applicationSupportDirectory.appending(path: "Panoptic/config.json")
  }

  public static func load(from url: URL) -> Config {
    guard let data = try? Data(contentsOf: url) else { return .default }
    return (try? JSONDecoder().decode(Config.self, from: data)) ?? .default
  }

  public static func save(_ config: Config, to url: URL) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try encoder.encode(config).write(to: url, options: .atomic)
  }
}
