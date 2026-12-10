import AppKit
import PanopticCore
import SwiftUI

struct OverviewView: View {
  @Environment(Monitor.self) private var monitor
  @Binding var route: Route

  var body: some View {
    HStack {
      Text("Panoptic").font(.headline)
      Spacer()
      Button {
        route = .settings
      } label: {
        Image(systemName: "gearshape")
      }
      .buttonStyle(.plain)
      .help("Settings")
      Button {
        NSApp.terminate(nil)
      } label: {
        Image(systemName: "power")
      }
      .buttonStyle(.plain)
      .help("Quit Panoptic")
    }

    let modules = monitor.settings.config.modules.filter { $0.showInPane && monitor.isAvailable($0.id) }
    if modules.isEmpty {
      Text("Every module is hidden. Turn one on in Settings.")
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.vertical, 12)
    }
    ForEach(modules) { module in
      Button {
        route = .detail(module.id)
      } label: {
        OverviewRow(module: module.id)
      }
      .buttonStyle(.plain)
    }
  }
}

struct OverviewRow: View {
  @Environment(Monitor.self) private var monitor
  var module: ModuleID

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: module.symbol)
        .foregroundStyle(monitor.tint(module))
        .frame(width: 20)
      VStack(alignment: .leading, spacing: 1) {
        Text(module.title).font(.callout.weight(.medium))
        Text(monitor.headline(for: module))
          .font(.caption)
          .monospacedDigit()
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      Spacer(minLength: 4)
      glance.frame(width: 90, height: 26)
      Image(systemName: "chevron.right")
        .font(.caption)
        .foregroundStyle(.tertiary)
    }
    .padding(8)
    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
    .contentShape(Rectangle())
  }

  @ViewBuilder private var glance: some View {
    switch module {
    case .cpu:
      Sparkline(values: monitor.values(.cpuBusy), ceiling: 1, tint: monitor.tint(module))
    case .gpu:
      Sparkline(values: monitor.values(.gpuBusy), ceiling: 1, tint: monitor.tint(module))
    case .battery:
      MeterBar(segments: [(monitor.snapshot.battery?.level ?? 0, monitor.tint(module))])
    case .memory:
      Sparkline(values: monitor.values(.memoryUsed), ceiling: 1, tint: monitor.tint(module))
    case .disk:
      DualSparkline(first: monitor.values(.diskRead), second: monitor.values(.diskWrite), tint: monitor.tint(module))
    case .network:
      DualSparkline(first: monitor.values(.networkDown), second: monitor.values(.networkUp), tint: monitor.tint(module))
    case .storage:
      MeterBar(segments: [(monitor.snapshot.bootVolume?.usedFraction ?? 0, monitor.tint(module))])
    }
  }
}
