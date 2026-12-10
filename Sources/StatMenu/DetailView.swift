import StatMenuCore
import SwiftUI

struct DetailView: View {
  var module: ModuleID

  @Environment(Monitor.self) private var monitor

  var body: some View {
    @Bindable var monitor = monitor
    VStack(spacing: 4) {
      if module != .storage {
        Picker("Range", selection: $monitor.chartRange) {
          Text("Live").tag(HistoryRange.live)
          Text("1 h").tag(HistoryRange.hour)
          Text("24 h").tag(HistoryRange.day)
          Text("7 d").tag(HistoryRange.week)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
      }
      switch module {
      case .cpu: CPUDetail()
      case .gpu: GPUDetail()
      case .battery: BatteryDetail()
      case .memory: MemoryDetail()
      case .disk: DiskDetail()
      case .storage: StorageDetail()
      case .network: NetworkDetail()
      }
    }
  }
}

struct CPUDetail: View {
  @Environment(Monitor.self) private var monitor

  var body: some View {
    let cpu = monitor.snapshot.cpu
    ChartCard {
      Sparkline(values: monitor.chartValues(.cpuBusy), ceiling: 1, tint: monitor.tint(.cpu))
    }
    StatRow(label: "User", value: formatPercent(cpu.total.user), tint: .blue)
    StatRow(label: "System", value: formatPercent(cpu.total.system), tint: .red)
    StatRow(label: "Idle", value: formatPercent(cpu.total.idle), tint: .gray)
    if cpu.loadAverage.count == 3 {
      StatRow(
        label: "Load average",
        value: cpu.loadAverage.map { String(format: "%.2f", $0) }.joined(separator: "  ")
      )
    }

    SectionTitle("Cores")
    HStack(alignment: .bottom, spacing: 3) {
      ForEach(Array(cpu.cores.enumerated()), id: \.offset) { _, core in
        CoreBar(load: core)
      }
    }
    .frame(height: 44)

    ProcessList(ranking: .cpu)
  }
}

struct CoreBar: View {
  var load: CPULoad

  var body: some View {
    GeometryReader { geometry in
      VStack(spacing: 0) {
        Spacer(minLength: 0)
        Rectangle().fill(.red).frame(height: geometry.size.height * CGFloat(load.system))
        Rectangle().fill(.blue).frame(height: geometry.size.height * CGFloat(load.user))
      }
    }
    .background(.quaternary)
    .clipShape(RoundedRectangle(cornerRadius: 2))
    .help(formatPercent(load.busy))
  }
}

struct GPUDetail: View {
  @Environment(Monitor.self) private var monitor

  var body: some View {
    let units = monitor.units
    ChartCard {
      Sparkline(values: monitor.chartValues(.gpuBusy), ceiling: 1, tint: monitor.tint(.gpu))
    }
    if let gpu = monitor.snapshot.gpu {
      StatRow(label: "Model", value: gpu.name)
      StatRow(label: "Utilisation", value: formatPercent(gpu.utilization), tint: monitor.tint(.gpu))
      StatRow(label: "Renderer", value: formatPercent(gpu.renderer))
      StatRow(label: "Tiler", value: formatPercent(gpu.tiler))
      SectionTitle("Memory")
      StatRow(label: "In use", value: formatBytes(gpu.memoryInUse, units: units))
      StatRow(label: "Allocated", value: formatBytes(gpu.memoryAllocated, units: units))
    } else {
      Text("This Mac reports no GPU statistics.").font(.callout).foregroundStyle(.secondary)
    }
  }
}

struct BatteryDetail: View {
  @Environment(Monitor.self) private var monitor

  var body: some View {
    if let battery = monitor.snapshot.battery {
      ChartCard {
        Sparkline(values: monitor.chartValues(.batteryLevel), ceiling: 1, tint: monitor.tint(.battery))
      }
      StatRow(label: "Charge", value: formatPercent(battery.level), tint: monitor.tint(.battery))
      StatRow(label: "State", value: state(of: battery))
      if let minutes = battery.minutesRemaining {
        StatRow(
          label: battery.isCharging ? "Until full" : "Remaining",
          value: String(format: "%d:%02d", minutes / 60, minutes % 60)
        )
      }
      StatRow(label: "Power", value: String(format: "%+.1f W", battery.watts))

      SectionTitle("Health")
      if let health = battery.health {
        StatRow(label: "Capacity", value: "\(formatPercent(health)) of design")
      }
      StatRow(label: "Cycles", value: "\(battery.cycleCount)")

      if !battery.devices.isEmpty {
        SectionTitle("Devices")
        ForEach(battery.devices) { device in
          StatRow(label: device.name, value: formatPercent(device.level))
        }
      }
    } else {
      Text("This Mac has no battery.").font(.callout).foregroundStyle(.secondary)
    }
  }

  private func state(of battery: BatterySnapshot) -> String {
    if battery.isCharging { return "Charging" }
    return battery.isPluggedIn ? "Plugged in, not charging" : "On battery"
  }
}

struct MemoryDetail: View {
  @Environment(Monitor.self) private var monitor

  var body: some View {
    let memory = monitor.snapshot.memory
    let units = monitor.units
    let total = Double(max(memory.total, 1))
    ChartCard {
      Sparkline(values: monitor.chartValues(.memoryUsed), ceiling: 1, tint: monitor.tint(.memory))
    }
    StatRow(
      label: "Used",
      value: "\(formatBytes(memory.used, units: units)) of \(formatBytes(memory.total, units: units))"
    )
    MeterBar(segments: [
      (Double(memory.app) / total, .blue),
      (Double(memory.wired) / total, .orange),
      (Double(memory.compressed) / total, .yellow),
      (Double(memory.cached) / total, .gray),
    ])
    .padding(.vertical, 2)
    StatRow(label: "App", value: formatBytes(memory.app, units: units), tint: .blue)
    StatRow(label: "Wired", value: formatBytes(memory.wired, units: units), tint: .orange)
    StatRow(label: "Compressed", value: formatBytes(memory.compressed, units: units), tint: .yellow)
    StatRow(label: "Cached files", value: formatBytes(memory.cached, units: units), tint: .gray)
    StatRow(label: "Free", value: formatBytes(memory.free, units: units), tint: .clear)

    SectionTitle("System")
    StatRow(label: "Pressure", value: memory.pressure.rawValue.capitalized, tint: pressureTint(memory.pressure))
    StatRow(
      label: "Swap",
      value: "\(formatBytes(memory.swapUsed, units: units)) of \(formatBytes(memory.swapTotal, units: units))"
    )

    ProcessList(ranking: .memory)
  }

  private func pressureTint(_ pressure: MemoryPressure) -> Color {
    switch pressure {
    case .normal: .green
    case .warning: .yellow
    case .critical: .red
    }
  }
}

struct DiskDetail: View {
  @Environment(Monitor.self) private var monitor

  var body: some View {
    let disk = monitor.snapshot.disk
    let units = monitor.units
    ChartCard {
      DualSparkline(
        first: monitor.chartValues(.diskRead),
        second: monitor.chartValues(.diskWrite),
        tint: monitor.tint(.disk)
      )
    }
    StatRow(label: "Read", value: formatRate(disk.readRate, units: units), tint: monitor.tint(.disk))
    StatRow(label: "Write", value: formatRate(disk.writeRate, units: units), tint: .pink)

    ForEach(disk.disks) { drive in
      SectionTitle(drive.name)
      StatRow(label: "Read", value: formatRate(drive.readRate, units: units))
      StatRow(label: "Write", value: formatRate(drive.writeRate, units: units))
      StatRow(label: "Read since boot", value: formatBytes(drive.totalRead, units: units))
      StatRow(label: "Written since boot", value: formatBytes(drive.totalWritten, units: units))
    }
  }
}

struct StorageDetail: View {
  @Environment(Monitor.self) private var monitor

  var body: some View {
    let units = monitor.units
    if monitor.snapshot.volumes.isEmpty {
      Text("No volumes found.").font(.callout).foregroundStyle(.secondary)
    }
    ForEach(monitor.snapshot.volumes) { volume in
      SectionTitle(volume.isInternal ? volume.name : "\(volume.name) · external")
      MeterBar(segments: [(volume.usedFraction, monitor.tint(.storage))])
        .padding(.vertical, 2)
      StatRow(
        label: "Used",
        value: "\(formatBytes(volume.used, units: units)) (\(formatPercent(volume.usedFraction)))"
      )
      StatRow(label: "Available", value: formatBytes(volume.available, units: units))
      StatRow(label: "Capacity", value: formatBytes(volume.total, units: units))
    }
  }
}

struct NetworkDetail: View {
  @Environment(Monitor.self) private var monitor

  var body: some View {
    let network = monitor.snapshot.network
    let units = monitor.units
    ChartCard {
      DualSparkline(
        first: monitor.chartValues(.networkDown),
        second: monitor.chartValues(.networkUp),
        tint: monitor.tint(.network)
      )
    }
    StatRow(label: "Download", value: formatRate(network.downRate, units: units), tint: monitor.tint(.network))
    StatRow(label: "Upload", value: formatRate(network.upRate, units: units), tint: .pink)

    ProcessList(ranking: .network)

    ForEach(network.interfaces) { interface in
      SectionTitle(interface.name)
      StatRow(
        label: "Rate",
        value:
          "↓ \(formatRate(interface.downRate, units: units))  ↑ \(formatRate(interface.upRate, units: units))"
      )
      StatRow(
        label: "Since boot",
        value:
          "↓ \(formatBytes(interface.totalDown, units: units))  ↑ \(formatBytes(interface.totalUp, units: units))"
      )
    }
  }
}
