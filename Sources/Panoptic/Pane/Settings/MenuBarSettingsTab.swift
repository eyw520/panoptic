import PanopticCore
import SwiftUI

extension MenuBarLayout {
  fileprivate var summary: String {
    switch self {
    case .dense:
      "A narrow chart for readings that move fast and a thin gauge for those that drift, labelled underneath."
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
