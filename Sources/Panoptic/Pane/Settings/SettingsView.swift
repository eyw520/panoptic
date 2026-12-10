import PanopticCore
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
