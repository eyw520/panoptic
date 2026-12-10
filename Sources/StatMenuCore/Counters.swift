public struct CPUTicks: Equatable, Sendable {
  public var user: UInt32
  public var system: UInt32
  public var idle: UInt32
  public var nice: UInt32

  public init(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32) {
    self.user = user
    self.system = system
    self.idle = idle
    self.nice = nice
  }
}

public struct CPULoad: Equatable, Sendable, Codable {
  public var user: Double
  public var system: Double
  public var idle: Double

  public var busy: Double { user + system }

  public static let idle = CPULoad(user: 0, system: 0, idle: 1)
}

// Kernel tick counters are 32-bit and wrap, so the differences are taken modulo 2^32.
public func cpuLoad(from previous: CPUTicks, to current: CPUTicks) -> CPULoad {
  let user = Double(current.user &- previous.user) + Double(current.nice &- previous.nice)
  let system = Double(current.system &- previous.system)
  let idle = Double(current.idle &- previous.idle)
  let total = user + system + idle
  guard total > 0 else { return .idle }
  return CPULoad(user: user / total, system: system / total, idle: idle / total)
}

// A byte counter that went backwards belongs to a device that was reset or replaced: no rate, never a wrapped one.
public func counterRate(previous: UInt64?, current: UInt64, seconds: Double) -> Double {
  guard let previous, seconds > 0, current >= previous else { return 0 }
  return Double(current - previous) / seconds
}
