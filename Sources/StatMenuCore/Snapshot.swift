public struct CPUSnapshot: Codable, Sendable {
  public var total: CPULoad
  public var cores: [CPULoad]
  public var loadAverage: [Double]
}

public enum MemoryPressure: String, Codable, Sendable {
  case normal, warning, critical
}

public struct MemorySnapshot: Codable, Sendable {
  public var total: UInt64
  public var app: UInt64
  public var wired: UInt64
  public var compressed: UInt64
  public var cached: UInt64
  public var swapUsed: UInt64
  public var swapTotal: UInt64
  public var pressure: MemoryPressure

  public var used: UInt64 { app + wired + compressed }
  public var free: UInt64 { total > used + cached ? total - used - cached : 0 }
  public var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
}

public struct DiskActivity: Codable, Sendable, Identifiable {
  public var name: String
  public var readRate: Double
  public var writeRate: Double
  public var totalRead: UInt64
  public var totalWritten: UInt64

  public var id: String { name }
}

public struct DiskSnapshot: Codable, Sendable {
  public var disks: [DiskActivity]

  public var readRate: Double { disks.reduce(0) { $0 + $1.readRate } }
  public var writeRate: Double { disks.reduce(0) { $0 + $1.writeRate } }
}

public struct Volume: Codable, Sendable, Identifiable {
  public var name: String
  public var path: String
  public var total: UInt64
  public var available: UInt64
  public var isInternal: Bool

  public var id: String { path }
  public var used: UInt64 { total > available ? total - available : 0 }
  public var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
}

public struct InterfaceActivity: Codable, Sendable, Identifiable {
  public var name: String
  public var downRate: Double
  public var upRate: Double
  public var totalDown: UInt64
  public var totalUp: UInt64
  public var isPhysical: Bool

  public var id: String { name }
}

public struct NetworkSnapshot: Codable, Sendable {
  public var interfaces: [InterfaceActivity]

  // Tunnels and bridges carry traffic that a physical interface also counts, so the headline sums physical ones only.
  public var downRate: Double { interfaces.filter(\.isPhysical).reduce(0) { $0 + $1.downRate } }
  public var upRate: Double { interfaces.filter(\.isPhysical).reduce(0) { $0 + $1.upRate } }
}

public struct GPUSnapshot: Codable, Sendable {
  public var name: String
  public var utilization: Double
  public var renderer: Double
  public var tiler: Double
  public var memoryInUse: UInt64
  public var memoryAllocated: UInt64
}

public struct DeviceBattery: Codable, Sendable, Identifiable {
  public var name: String
  public var level: Double

  public var id: String { name }
}

public struct BatterySnapshot: Codable, Sendable {
  public var level: Double
  public var isCharging: Bool
  public var isPluggedIn: Bool
  public var minutesRemaining: Int?
  public var cycleCount: Int
  public var health: Double?
  public var watts: Double
  public var devices: [DeviceBattery]
}

public struct Snapshot: Codable, Sendable {
  public var cpu: CPUSnapshot
  public var gpu: GPUSnapshot?
  public var battery: BatterySnapshot?
  public var memory: MemorySnapshot
  public var disk: DiskSnapshot
  public var volumes: [Volume]
  public var network: NetworkSnapshot

  public var bootVolume: Volume? { volumes.first { $0.path == "/" } ?? volumes.first }
}
