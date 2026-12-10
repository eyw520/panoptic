import PanopticCore
import SwiftUI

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
