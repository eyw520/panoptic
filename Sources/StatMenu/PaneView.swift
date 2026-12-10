import AppKit
import StatMenuCore
import SwiftUI

enum Route: Equatable {
  case overview
  case detail(ModuleID)
  case settings
}

// Navigation lives in an observable object because view-local state needs a compiler plugin that only the full IDE ships.
@MainActor
@Observable
final class Navigator {
  var route: Route = .overview
}

struct PaneView: View {
  @Environment(Navigator.self) private var navigator

  var body: some View {
    @Bindable var navigator = navigator
    VStack(spacing: 8) {
      switch navigator.route {
      case .overview:
        OverviewView(route: $navigator.route)
      case .detail(let module):
        PaneHeader(title: module.title, route: $navigator.route)
        DetailView(module: module)
      case .settings:
        PaneHeader(title: "Settings", route: $navigator.route)
        SettingsView()
      }
    }
    .padding(12)
    .frame(width: 320)
  }
}

struct PaneHeader: View {
  var title: String
  @Binding var route: Route

  var body: some View {
    HStack {
      Button {
        route = .overview
      } label: {
        Label("Overview", systemImage: "chevron.left")
      }
      .buttonStyle(.plain)
      .foregroundStyle(.secondary)
      Spacer()
      Text(title).font(.headline)
    }
  }
}

struct OverviewView: View {
  @Environment(Monitor.self) private var monitor
  @Binding var route: Route

  var body: some View {
    HStack {
      Text("StatMenu").font(.headline)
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
      .help("Quit StatMenu")
    }

    let modules = monitor.settings.config.modules.filter(\.showInPane)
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
        .foregroundStyle(module.tint)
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
      Sparkline(values: monitor.values(.cpuBusy), ceiling: 1, tint: module.tint)
    case .memory:
      Sparkline(values: monitor.values(.memoryUsed), ceiling: 1, tint: module.tint)
    case .disk:
      DualSparkline(first: monitor.values(.diskRead), second: monitor.values(.diskWrite), tint: module.tint)
    case .network:
      DualSparkline(first: monitor.values(.networkDown), second: monitor.values(.networkUp), tint: module.tint)
    case .storage:
      MeterBar(segments: [(monitor.snapshot.bootVolume?.usedFraction ?? 0, module.tint)])
    }
  }
}

struct DualSparkline: View {
  var first: [Double]
  var second: [Double]
  var tint: Color

  var body: some View {
    let ceiling = max(first.max() ?? 0, second.max() ?? 0)
    ZStack {
      Sparkline(values: first, ceiling: ceiling, tint: tint)
      Sparkline(values: second, ceiling: ceiling, tint: .pink, filled: false)
    }
  }
}
