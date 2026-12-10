import Darwin
import Foundation

public final class SystemSampler {
  private let host = mach_host_self()
  private var previousTicks: [CPUTicks] = []
  private var previousDisks: [String: ByteCounters] = [:]
  private var previousInterfaces: [String: ByteCounters] = [:]
  private var previousTime: TimeInterval?
  private var volumes: [Volume] = []
  private var volumesReadAt: TimeInterval?

  // Capacity moves slowly and reading it touches every mounted filesystem, so it is refreshed far less often than the counters.
  private let volumeRefreshSeconds: TimeInterval = 30

  public init() {}

  public func sample() -> Snapshot {
    let now = ProcessInfo.processInfo.systemUptime
    let elapsed = previousTime.map { now - $0 } ?? 0
    defer { previousTime = now }

    if volumesReadAt.map({ now - $0 >= volumeRefreshSeconds }) ?? true {
      volumes = readVolumes()
      volumesReadAt = now
    }

    return Snapshot(
      cpu: sampleCPU(),
      gpu: readGPU(),
      battery: readBattery(),
      memory: readMemory(host: host),
      disk: DiskSnapshot(disks: sampleDisks(elapsed: elapsed)),
      volumes: volumes,
      network: NetworkSnapshot(interfaces: sampleInterfaces(elapsed: elapsed))
    )
  }

  private func sampleCPU() -> CPUSnapshot {
    let ticks = readCoreTicks(host: host)
    defer { previousTicks = ticks }
    let cores =
      ticks.count == previousTicks.count
      ? zip(previousTicks, ticks).map { cpuLoad(from: $0, to: $1) }
      : ticks.map { _ in CPULoad.idle }
    let count = Double(max(cores.count, 1))
    let user = cores.reduce(0) { $0 + $1.user } / count
    let system = cores.reduce(0) { $0 + $1.system } / count
    return CPUSnapshot(
      total: cores.isEmpty ? .idle : CPULoad(user: user, system: system, idle: 1 - user - system),
      cores: cores,
      loadAverage: readLoadAverage()
    )
  }

  private func sampleDisks(elapsed: Double) -> [DiskActivity] {
    let counters = readDiskCounters()
    defer { previousDisks = Dictionary(counters.map { ($0.name, $0) }) { first, _ in first } }
    return counters.filter { $0.incoming > 0 || $0.outgoing > 0 }.map { disk in
      let previous = previousDisks[disk.name]
      return DiskActivity(
        name: disk.name,
        readRate: counterRate(previous: previous?.incoming, current: disk.incoming, seconds: elapsed),
        writeRate: counterRate(previous: previous?.outgoing, current: disk.outgoing, seconds: elapsed),
        totalRead: disk.incoming,
        totalWritten: disk.outgoing
      )
    }
  }

  private func sampleInterfaces(elapsed: Double) -> [InterfaceActivity] {
    let counters = readInterfaceCounters()
    defer { previousInterfaces = Dictionary(counters.map { ($0.name, $0) }) { first, _ in first } }
    return
      counters
      .filter { $0.incoming > 0 || $0.outgoing > 0 }
      .sorted { $0.incoming + $0.outgoing > $1.incoming + $1.outgoing }
      .map { interface in
        let previous = previousInterfaces[interface.name]
        return InterfaceActivity(
          name: interface.name,
          downRate: counterRate(
            previous: previous?.incoming,
            current: interface.incoming,
            seconds: elapsed
          ),
          upRate: counterRate(previous: previous?.outgoing, current: interface.outgoing, seconds: elapsed),
          totalDown: interface.incoming,
          totalUp: interface.outgoing,
          isPhysical: interface.name.hasPrefix("en") || interface.name.hasPrefix("pdp_ip")
        )
      }
  }
}
