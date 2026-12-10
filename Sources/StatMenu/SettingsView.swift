import AppKit
import StatMenuCore
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
  case modules = "Modules"
  case menuBar = "Menu Bar"
  case alerts = "Alerts"
  case general = "General"

  var id: String { rawValue }
}

struct SettingsView: View {
  @Environment(Navigator.self) private var navigator

  var body: some View {
    @Bindable var navigator = navigator
    Picker("Section", selection: $navigator.settingsTab) {
      ForEach(SettingsTab.allCases) { Text($0.rawValue).tag($0) }
    }
    .pickerStyle(.segmented)
    .labelsHidden()

    switch navigator.settingsTab {
    case .modules: ModuleSettingsTab()
    case .menuBar: MenuBarSettingsTab()
    case .alerts: AlertSettingsTab()
    case .general: GeneralSettingsTab()
    }
  }
}

struct SettingRow<Control: View>: View {
  var label: String
  var detail: String?
  @ViewBuilder var control: Control

  var body: some View {
    HStack {
      Text(label)
      Spacer()
      if let detail {
        Text(detail).monospacedDigit().foregroundStyle(.secondary)
      }
      control
    }
    .font(.callout)
  }
}

struct ModuleSettingsTab: View {
  @Environment(SettingsStore.self) private var settings

  var body: some View {
    @Bindable var settings = settings
    HStack {
      Spacer()
      Text("Pane").frame(width: 40)
      Text("Chart").frame(width: 40)
      Text("Value").frame(width: 40)
      Spacer().frame(width: 44)
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
    .padding(.top, 6)
    ForEach($settings.config.modules) { $module in
      HStack {
        Menu {
          ForEach(TintName.allCases) { name in
            Button(name.rawValue.capitalized) { module.tint = name }
          }
          Divider()
          Button("Default") { module.tint = nil }
        } label: {
          Image(systemName: module.id.symbol).foregroundStyle(module.color)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .frame(width: 20)
        .help("Change colour")
        Text(module.id.title)
        Spacer()
        Toggle("Show in pane", isOn: $module.showInPane).labelsHidden().frame(width: 40)
        Toggle("Chart in menu bar", isOn: $module.showInMenuBar).labelsHidden().frame(width: 40)
        Toggle("Value in menu bar", isOn: $module.showValue).labelsHidden().frame(width: 40)
        HStack(spacing: 4) {
          moveButton(module.id, by: -1, symbol: "chevron.up")
          moveButton(module.id, by: 1, symbol: "chevron.down")
        }
        .frame(width: 44)
      }
      .toggleStyle(.checkbox)
      .font(.callout)
    }
    Text("Chart and Value control what the menu bar shows for each module. Click a module's icon to change its colour.")
      .font(.caption2)
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func moveButton(_ id: ModuleID, by offset: Int, symbol: String) -> some View {
    let modules = settings.config.modules
    let index = modules.firstIndex { $0.id == id } ?? 0
    let target = index + offset
    return Button {
      settings.config.modules.swapAt(index, target)
    } label: {
      Image(systemName: symbol)
    }
    .buttonStyle(.plain)
    .disabled(!modules.indices.contains(target))
  }
}

extension MenuBarLayout {
  fileprivate var summary: String {
    switch self {
    case .dense:
      "A narrow chart for readings that move fast and a lettered gauge for those that drift, labelled inside."
    case .charts: "A wide chart per module with its caption beside it."
    case .compact: "One thin level gauge per module, in the order set under Modules. Charts and values are hidden."
    }
  }
}

struct MenuBarSettingsTab: View {
  @Environment(SettingsStore.self) private var settings

  var body: some View {
    @Bindable var settings = settings
    let layout = settings.config.menuBar.layout
    let isCompact = layout == .compact

    SectionTitle("Layout")
    Picker("Layout", selection: $settings.config.menuBar.layout) {
      Text("Dense").tag(MenuBarLayout.dense)
      Text("Charts").tag(MenuBarLayout.charts)
      Text("Gauges").tag(MenuBarLayout.compact)
    }
    .pickerStyle(.segmented)
    .labelsHidden()
    Text(layout.summary)
      .font(.caption2)
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, alignment: .leading)

    if layout == .dense {
      SectionTitle("Shown as")
      ForEach($settings.config.modules) { $module in
        let automatic = module.id.defaultMenuBarForm == .chart ? "Automatic (chart)" : "Automatic (gauge)"
        Picker(module.id.title, selection: $module.menuBarForm) {
          Text(automatic).tag(MenuBarForm?.none)
          Text("Chart").tag(MenuBarForm?.some(.chart))
          Text("Gauge").tag(MenuBarForm?.some(.gauge))
        }
        .font(.callout)
      }
    }

    SectionTitle("Charts")
    Picker("Style", selection: $settings.config.menuBar.chartStyle) {
      Text("Filled area").tag(MenuBarChartStyle.area)
      Text("Bars").tag(MenuBarChartStyle.bars)
    }
    .font(.callout)
    .disabled(isCompact)
    SettingRow(label: "Width", detail: "\(settings.config.menuBar.chartWidth) pt") {
      Stepper(
        "Width", value: $settings.config.menuBar.chartWidth, in: MenuBarSettings.chartWidthRange, step: 2
      )
      .labelsHidden()
      .disabled(layout != .charts)
    }
    SettingRow(label: "Captions (CPU, MEM…)") {
      Toggle("Captions", isOn: $settings.config.menuBar.showCaptions)
        .labelsHidden()
        .toggleStyle(.switch)
        .controlSize(.small)
        .disabled(isCompact)
    }
    Text(
      "The menu bar is drawn in one colour so it follows the light or dark bar; module colours apply inside the pane."
    )
    .font(.caption2)
    .foregroundStyle(.secondary)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct AlertSettingsTab: View {
  @Environment(SettingsStore.self) private var settings

  private static let sustainChoices: [Double] = [0, 30, 60, 120, 300, 600]

  var body: some View {
    @Bindable var settings = settings

    SectionTitle("Notify me when")
    ForEach($settings.config.alerts) { $rule in
      HStack {
        Toggle(
          rule.summary,
          isOn: Binding(
            get: { rule.isEnabled },
            set: { enabled in
              rule.isEnabled = enabled
              if enabled { Notifier.requestPermission() }
            }
          )
        )
        .toggleStyle(.checkbox)
        Spacer()
        Stepper("Threshold", value: $rule.threshold, in: AlertRule.thresholdRange, step: 5).labelsHidden()
      }
      .font(.callout)
      Picker("Held", selection: $rule.sustainSeconds) {
        ForEach(choices(including: rule.sustainSeconds), id: \.self) { seconds in
          Text(label(for: seconds)).tag(seconds)
        }
      }
      .font(.caption)
      .controlSize(.small)
      .padding(.leading, 20)
      .disabled(!rule.isEnabled)
    }

    Text(
      Notifier.isAvailable
        ? "Each alert fires once, then waits until the reading has recovered. The battery alert only fires on battery power."
        : "Notifications need the installed app: run `make install`."
    )
    .font(.caption2)
    .foregroundStyle(.secondary)
    .frame(maxWidth: .infinity, alignment: .leading)
    HStack {
      Button("Send a test notification") {
        Notifier.post(title: "StatMenu", body: "Alerts will look like this.")
      }
      .disabled(!Notifier.isAvailable)
      Spacer()
    }
    .font(.callout)
  }

  private func choices(including current: Double) -> [Double] {
    Self.sustainChoices.contains(current) ? Self.sustainChoices : (Self.sustainChoices + [current]).sorted()
  }

  private func label(for seconds: Double) -> String {
    var rule = AlertRule.defaults[0]
    rule.sustainSeconds = seconds
    return rule.sustainLabel
  }
}

struct GeneralSettingsTab: View {
  @Environment(SettingsStore.self) private var settings
  @Environment(LoginItem.self) private var loginItem

  var body: some View {
    @Bindable var settings = settings

    SectionTitle("Startup")
    SettingRow(label: "Launch at login") {
      Toggle("Launch at login", isOn: Binding(get: { loginItem.isEnabled }, set: { loginItem.set($0) }))
        .labelsHidden()
        .toggleStyle(.switch)
        .controlSize(.small)
        .disabled(!loginItem.isAvailable)
    }
    if let note = loginItem.isAvailable ? loginItem.problem : "Available once installed with `make install`." {
      Text(note).font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
    }

    let shortcut = HotKeySpec(settings.config.hotkey)
    SettingRow(label: "Global shortcut", detail: shortcut?.symbols ?? "invalid") {
      Toggle("Global shortcut", isOn: $settings.config.hotkeyEnabled)
        .labelsHidden()
        .toggleStyle(.switch)
        .controlSize(.small)
        .disabled(shortcut == nil)
    }
    Text(
      HotKeyCenter.shared.isRefused
        ? "Another app already uses these keys. Pick different ones with `hotkey` in the config file."
        : "Opens and closes the pane from anywhere. Change the keys with `hotkey` in the config file, e.g. `ctrl+opt+cmd+s`."
    )
    .font(.caption2)
    .foregroundStyle(.secondary)
    .frame(maxWidth: .infinity, alignment: .leading)

    SectionTitle("Sampling")
    Picker("Refresh every", selection: $settings.config.refreshSeconds) {
      ForEach(refreshChoices, id: \.self) { seconds in
        Text(seconds < 1 ? "\(seconds, specifier: "%.1f") s" : "\(seconds, specifier: "%.0f") s").tag(seconds)
      }
    }
    .font(.callout)
    SettingRow(label: "Live history", detail: "\(settings.config.historySamples) samples") {
      Stepper("Live history", value: $settings.config.historySamples, in: Config.historyRange, step: 10)
        .labelsHidden()
    }
    SettingRow(label: "Top processes", detail: "\(settings.config.topProcessCount)") {
      Stepper("Top processes", value: $settings.config.topProcessCount, in: Config.topProcessRange)
        .labelsHidden()
    }

    SectionTitle("Display")
    Picker("Byte units", selection: $settings.config.byteUnits) {
      Text("Binary (GiB)").tag(ByteUnits.binary)
      Text("Decimal (GB)").tag(ByteUnits.decimal)
    }
    .font(.callout)

    SectionTitle("Config file")
    HStack {
      Button("Reveal in Finder") {
        try? ConfigFile.save(settings.config, to: settings.url)
        NSWorkspace.shared.activateFileViewerSelecting([settings.url])
      }
      Button("Reload") { settings.reload() }
      Spacer()
    }
    .font(.callout)
  }

  private var refreshChoices: [Double] {
    let standard: [Double] = [0.5, 1, 2, 5, 10, 30]
    let current = settings.config.refreshSeconds
    return standard.contains(current) ? standard : (standard + [current]).sorted()
  }
}
