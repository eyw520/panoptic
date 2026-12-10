import AppKit
import PanopticCore
import SwiftUI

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
