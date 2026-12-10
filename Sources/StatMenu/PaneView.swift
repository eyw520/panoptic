import AppKit
import StatMenuCore
import SwiftUI

enum Route: Hashable {
  case overview
  case detail(ModuleID)
  case settings
}

// Navigation lives in an observable object because view-local state needs a compiler plugin that only the full IDE ships.
@MainActor
@Observable
final class Navigator {
  private(set) var route: Route
  private(set) var isDrillingIn = true
  var pageHeight: CGFloat?
  var settingsTab: SettingsTab = .modules
  var draggedModule: ModuleID?

  init(route: Route = .overview) {
    self.route = route
  }

  // The direction is published one turn before the route, so the page being removed already carries the matching exit edge.
  func go(to destination: Route) {
    guard destination != route else { return }
    isDrillingIn = destination != .overview
    Task {
      withAnimation(.snappy(duration: 0.28)) { route = destination }
    }
  }
}

struct PaneView: View {
  @Environment(Navigator.self) private var navigator

  static let width: CGFloat = 320

  var body: some View {
    let route = Binding(get: { navigator.route }, set: { navigator.go(to: $0) })
    let entering: Edge = navigator.isDrillingIn ? .trailing : .leading
    let leaving: Edge = navigator.isDrillingIn ? .leading : .trailing
    ZStack(alignment: .top) {
      VStack(spacing: 8) {
        switch navigator.route {
        case .overview:
          OverviewView(route: route)
        case .detail(let module):
          PaneHeader(title: module.title, route: route)
          DetailView(module: module)
        case .settings:
          PaneHeader(title: "Settings", route: route)
          SettingsView()
        }
      }
      .padding(12)
      .frame(width: Self.width)
      .fixedSize(horizontal: false, vertical: true)
      .onGeometryChange(for: CGFloat.self) {
        $0.size.height
      } action: {
        navigator.pageHeight = $0
      }
      .id(navigator.route)
      .transition(
        .asymmetric(
          insertion: .move(edge: entering).combined(with: .opacity),
          removal: .move(edge: leaving).combined(with: .opacity)
        )
      )
    }
    .frame(width: Self.width, height: navigator.pageHeight, alignment: .top)
    .clipped()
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
