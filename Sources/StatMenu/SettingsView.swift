import AppKit
import StatMenuCore
import SwiftUI

struct SettingsView: View {
  @Environment(SettingsStore.self) private var settings

  var body: some View {
    @Bindable var settings = settings

    SectionTitle("Modules · pane and menu bar")
    HStack {
      Spacer()
      Text("Pane").frame(width: 40)
      Text("Chart").frame(width: 40)
      Text("Value").frame(width: 40)
      Spacer().frame(width: 44)
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
    ForEach($settings.config.modules) { $module in
      HStack {
        Image(systemName: module.id.symbol).foregroundStyle(module.id.tint).frame(width: 20)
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

    SectionTitle("Sampling")
    Picker("Refresh every", selection: $settings.config.refreshSeconds) {
      ForEach(refreshChoices, id: \.self) { seconds in
        Text(seconds < 1 ? "\(seconds, specifier: "%.1f") s" : "\(seconds, specifier: "%.0f") s").tag(seconds)
      }
    }
    HStack {
      Text("History")
      Spacer()
      Text("\(settings.config.historySamples) samples").monospacedDigit().foregroundStyle(.secondary)
      Stepper("History", value: $settings.config.historySamples, in: Config.historyRange, step: 10)
        .labelsHidden()
    }
    HStack {
      Text("Top processes")
      Spacer()
      Text("\(settings.config.topProcessCount)").monospacedDigit().foregroundStyle(.secondary)
      Stepper("Top processes", value: $settings.config.topProcessCount, in: Config.topProcessRange)
        .labelsHidden()
    }

    SectionTitle("Display")
    Picker("Byte units", selection: $settings.config.byteUnits) {
      Text("Binary (GiB)").tag(ByteUnits.binary)
      Text("Decimal (GB)").tag(ByteUnits.decimal)
    }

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
