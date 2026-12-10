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

struct Sparkline: View {
  var values: [Double]
  var ceiling: Double?
  var tint: Color
  var filled = true

  var body: some View {
    GeometryReader { geometry in
      let top = max(ceiling ?? (values.max() ?? 0), .leastNonzeroMagnitude)
      let step = values.count > 1 ? geometry.size.width / CGFloat(values.count - 1) : 0
      let points = values.enumerated().map { index, value in
        CGPoint(
          x: CGFloat(index) * step,
          y: geometry.size.height * (1 - CGFloat(min(max(value / top, 0), 1)))
        )
      }
      if points.count > 1 {
        if filled {
          Path { path in
            let floor = geometry.size.height
            let left = CGPoint(x: points[0].x, y: floor)
            let right = CGPoint(x: points[points.count - 1].x, y: floor)
            path.addLines([left] + points + [right])
            path.closeSubpath()
          }
          .fill(tint.opacity(0.2))
        }
        Path { path in
          path.addLines(points)
        }
        .stroke(tint, style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
      }
    }
  }
}

struct ChartCard<Content: View>: View {
  @ViewBuilder var content: Content

  var body: some View {
    ZStack { content }
      .frame(height: 64)
      .padding(6)
      .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
  }
}

struct SectionTitle: View {
  var text: String

  init(_ text: String) {
    self.text = text
  }

  var body: some View {
    Text(text.uppercased())
      .font(.caption2.weight(.semibold))
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.top, 6)
  }
}

struct StatRow: View {
  var label: String
  var value: String
  var tint: Color?

  var body: some View {
    HStack(spacing: 6) {
      if let tint {
        Circle().fill(tint).frame(width: 7, height: 7)
      }
      Text(label).foregroundStyle(.secondary)
      Spacer()
      Text(value).monospacedDigit()
    }
    .font(.callout)
  }
}

struct MeterBar: View {
  var segments: [(fraction: Double, tint: Color)]

  var body: some View {
    GeometryReader { geometry in
      HStack(spacing: 0) {
        ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
          Rectangle()
            .fill(segment.tint)
            .frame(width: geometry.size.width * CGFloat(min(max(segment.fraction, 0), 1)))
        }
        Spacer(minLength: 0)
      }
    }
    .frame(height: 8)
    .background(.quaternary)
    .clipShape(Capsule())
  }
}

struct ProcessGroupRow: View {
  var group: ProcessGroup
  var value: String

  var body: some View {
    HStack(spacing: 6) {
      icon.frame(width: 18, height: 18)
      VStack(alignment: .leading, spacing: 0) {
        Text(group.name).font(.callout).lineLimit(1)
        if let caption {
          Text(caption).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
      }
      Spacer(minLength: 6)
      Text(value).font(.callout).monospacedDigit()
    }
    .help(group.executables.joined(separator: ", "))
    .contentShape(Rectangle())
    .contextMenu {
      Button("Quit \(group.name)") { ProcessActions.stop(group, force: false) }
      Button("Force Quit \(group.name)") { ProcessActions.stop(group, force: true) }
      Divider()
      Button("Open Activity Monitor") { ProcessActions.openActivityMonitor() }
    }
  }

  @ViewBuilder private var icon: some View {
    if let bundlePath = group.bundlePath {
      Image(nsImage: NSWorkspace.shared.icon(forFile: bundlePath)).resizable()
    } else {
      Image(systemName: group.launcher == nil ? "gearshape.2" : "terminal")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
  }

  // A renamed daemon keeps its real name here, so the row can still be matched against other tools.
  private var caption: String? {
    var parts: [String] = []
    if let launcher = group.launcher { parts.append("via \(launcher)") }
    if group.bundlePath == nil, let executable = group.executables.first, executable != group.name {
      parts.append(group.executables.count > 1 ? "\(executable) +\(group.executables.count - 1)" : executable)
    }
    if group.count > 1 { parts.append("\(group.count) processes") }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
}

@MainActor
enum ProcessActions {
  // An app is asked to quit the way the Dock would ask, so it can save; anything else, or a forced stop, is signalled directly.
  static func stop(_ group: ProcessGroup, force: Bool) {
    if !force, let bundlePath = group.bundlePath {
      let apps = group.pids.compactMap { NSRunningApplication(processIdentifier: $0) }
      if let app = apps.first(where: { $0.bundleURL?.path == bundlePath }), app.terminate() { return }
    }
    for pid in group.pids where pid > 1 {
      kill(pid, force ? SIGKILL : SIGTERM)
    }
  }

  static func openActivityMonitor() {
    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
  }
}

struct ProcessList: View {
  enum Ranking {
    case cpu, memory, network
  }

  @Environment(Monitor.self) private var monitor
  var ranking: Ranking

  var body: some View {
    let count = monitor.settings.config.topProcessCount
    if count > 0 {
      VStack(spacing: 4) {
        SectionTitle(ranking == .network ? "Top apps by traffic" : "Top processes")
        let rows = ranked.prefix(count)
        if rows.isEmpty {
          Text(monitor.processes.isEmpty ? "Reading…" : "No traffic right now.")
            .font(.callout)
            .foregroundStyle(.tertiary)
        }
        ForEach(rows) { row in
          ProcessGroupRow(group: row, value: value(for: row))
        }
      }
      .onAppear {
        monitor.processInterest += 1
        if ranking == .network { monitor.trafficInterest += 1 }
      }
      .onDisappear {
        monitor.processInterest -= 1
        if ranking == .network { monitor.trafficInterest -= 1 }
      }
    }
  }

  private var ranked: [ProcessGroup] {
    switch ranking {
    case .cpu: monitor.processes.sorted { $0.cpuPercent > $1.cpuPercent }
    case .memory: monitor.processes.sorted { $0.memoryBytes > $1.memoryBytes }
    case .network:
      monitor.processes
        .filter { $0.downRate + $0.upRate > 0 }
        .sorted { $0.downRate + $0.upRate > $1.downRate + $1.upRate }
    }
  }

  private func value(for row: ProcessGroup) -> String {
    switch ranking {
    case .cpu: String(format: "%.1f%%", row.cpuPercent)
    case .memory: formatBytes(row.memoryBytes, units: monitor.units)
    case .network:
      "↓ \(formatCompactBytes(row.downRate, units: monitor.units))  ↑ \(formatCompactBytes(row.upRate, units: monitor.units))"
    }
  }
}
