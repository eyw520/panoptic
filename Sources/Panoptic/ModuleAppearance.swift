import PanopticCore
import SwiftUI

extension ModuleID {
  var title: String {
    switch self {
    case .cpu: "CPU"
    case .gpu: "GPU"
    case .memory: "Memory"
    case .disk: "Disk I/O"
    case .storage: "Storage"
    case .network: "Network"
    case .battery: "Battery"
    }
  }

  var symbol: String {
    switch self {
    case .cpu: "cpu"
    case .gpu: "display"
    case .memory: "memorychip"
    case .disk: "arrow.up.arrow.down.circle"
    case .storage: "internaldrive"
    case .network: "network"
    case .battery: "battery.75percent"
    }
  }

  var defaultTint: TintName {
    switch self {
    case .cpu: .blue
    case .gpu: .indigo
    case .memory: .green
    case .disk: .orange
    case .storage: .purple
    case .network: .teal
    case .battery: .mint
    }
  }
}

extension TintName {
  var color: Color {
    switch self {
    case .blue: .blue
    case .indigo: .indigo
    case .purple: .purple
    case .pink: .pink
    case .red: .red
    case .orange: .orange
    case .yellow: .yellow
    case .green: .green
    case .mint: .mint
    case .teal: .teal
    case .gray: .gray
    }
  }
}

extension ModuleSettings {
  var color: Color { (tint ?? id.defaultTint).color }
}
