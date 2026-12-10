@preconcurrency import Darwin
import Foundation
import IOKit

struct ByteCounters {
  var name: String
  var incoming: UInt64
  var outgoing: UInt64
}

func systemValue<T: BitwiseCopyable>(_ name: String, initial: T) -> T? {
  var value = initial
  var size = MemoryLayout<T>.stride
  return sysctlbyname(name, &value, &size, nil, 0) == 0 ? value : nil
}

func readCoreTicks(host: mach_port_t) -> [CPUTicks] {
  var coreCount: natural_t = 0
  var info: processor_info_array_t?
  var infoCount: mach_msg_type_number_t = 0
  guard
    host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &coreCount, &info, &infoCount) == KERN_SUCCESS,
    let info
  else { return [] }
  defer {
    let size = vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
    vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), size)
  }
  return (0..<Int(coreCount)).map { core in
    let base = core * Int(CPU_STATE_MAX)
    func ticks(_ state: Int32) -> UInt32 { UInt32(bitPattern: info[base + Int(state)]) }
    return CPUTicks(
      user: ticks(CPU_STATE_USER),
      system: ticks(CPU_STATE_SYSTEM),
      idle: ticks(CPU_STATE_IDLE),
      nice: ticks(CPU_STATE_NICE)
    )
  }
}

func readLoadAverage() -> [Double] {
  var averages = [Double](repeating: 0, count: 3)
  return getloadavg(&averages, 3) == 3 ? averages : []
}

func readMemory(host: mach_port_t) -> MemorySnapshot {
  var stats = vm_statistics64()
  var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
  let result = withUnsafeMutablePointer(to: &stats) { pointer in
    pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
      host_statistics64(host, HOST_VM_INFO64, $0, &count)
    }
  }
  if result != KERN_SUCCESS { stats = vm_statistics64() }

  let page = UInt64(systemValue("hw.pagesize", initial: Int64(0)) ?? 16384)
  let purgeable = UInt64(stats.purgeable_count)
  let appPages = UInt64(stats.internal_page_count)
  let swap = systemValue("vm.swapusage", initial: xsw_usage())
  let level = systemValue("kern.memorystatus_vm_pressure_level", initial: Int32(1)) ?? 1
  let pressure: MemoryPressure = level >= 4 ? .critical : level >= 2 ? .warning : .normal

  return MemorySnapshot(
    total: ProcessInfo.processInfo.physicalMemory,
    app: (appPages > purgeable ? appPages - purgeable : 0) * page,
    wired: UInt64(stats.wire_count) * page,
    compressed: UInt64(stats.compressor_page_count) * page,
    cached: (UInt64(stats.external_page_count) + purgeable) * page,
    swapUsed: swap?.xsu_used ?? 0,
    swapTotal: swap?.xsu_total ?? 0,
    pressure: pressure
  )
}

func readDiskCounters() -> [ByteCounters] {
  var iterator: io_iterator_t = 0
  let matching = IOServiceMatching("IOBlockStorageDriver")
  guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else { return [] }
  defer { IOObjectRelease(iterator) }

  var disks: [ByteCounters] = []
  while true {
    let driver = IOIteratorNext(iterator)
    guard driver != 0 else { break }
    defer { IOObjectRelease(driver) }
    let property = IORegistryEntryCreateCFProperty(driver, "Statistics" as CFString, kCFAllocatorDefault, 0)
    guard let statistics = property?.takeRetainedValue() as? [String: Any] else { continue }
    let name =
      IORegistryEntrySearchCFProperty(
        driver,
        kIOServicePlane,
        "BSD Name" as CFString,
        kCFAllocatorDefault,
        IOOptionBits(kIORegistryIterateRecursively)
      ) as? String
    disks.append(
      ByteCounters(
        name: name ?? "disk\(disks.count)",
        incoming: (statistics["Bytes (Read)"] as? NSNumber)?.uint64Value ?? 0,
        outgoing: (statistics["Bytes (Write)"] as? NSNumber)?.uint64Value ?? 0
      )
    )
  }
  return disks.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
}

// The routing sysctl is the only source of 64-bit interface counters; getifaddrs reports 32-bit ones that wrap every 4 GiB.
func readInterfaceCounters() -> [ByteCounters] {
  var request: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
  var length = 0
  guard sysctl(&request, UInt32(request.count), nil, &length, nil, 0) == 0, length > 0 else { return [] }
  var buffer = [UInt8](repeating: 0, count: length)
  guard sysctl(&request, UInt32(request.count), &buffer, &length, nil, 0) == 0 else { return [] }

  var interfaces: [ByteCounters] = []
  buffer.withUnsafeBytes { raw in
    var offset = 0
    while offset + MemoryLayout<if_msghdr>.size <= length {
      let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
      let messageLength = Int(header.ifm_msglen)
      guard messageLength > 0 else { break }
      defer { offset += messageLength }
      guard
        Int32(header.ifm_type) == RTM_IFINFO2,
        offset + MemoryLayout<if_msghdr2>.size <= length
      else { continue }
      let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
      guard message.ifm_flags & IFF_LOOPBACK == 0 else { continue }
      var nameBuffer = [CChar](repeating: 0, count: Int(IF_NAMESIZE) + 1)
      guard if_indextoname(UInt32(message.ifm_index), &nameBuffer) != nil else { continue }
      let name = String(decoding: nameBuffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
      interfaces.append(
        ByteCounters(
          name: name,
          incoming: message.ifm_data.ifi_ibytes,
          outgoing: message.ifm_data.ifi_obytes
        )
      )
    }
  }
  return interfaces
}

func readVolumes() -> [Volume] {
  let keys: Set<URLResourceKey> = [
    .volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
    .volumeAvailableCapacityKey, .volumeIsInternalKey,
  ]
  let urls =
    FileManager.default.mountedVolumeURLs(
      includingResourceValuesForKeys: Array(keys),
      options: [.skipHiddenVolumes]
    ) ?? []
  return urls.compactMap { url in
    guard
      let values = try? url.resourceValues(forKeys: keys),
      let total = values.volumeTotalCapacity, total > 0
    else { return nil }
    let important = values.volumeAvailableCapacityForImportantUsage ?? 0
    let available = important > 0 ? important : Int64(values.volumeAvailableCapacity ?? 0)
    return Volume(
      name: values.volumeName ?? url.lastPathComponent,
      path: url.path,
      total: UInt64(total),
      available: UInt64(max(available, 0)),
      isInternal: values.volumeIsInternal ?? false
    )
  }
}

public actor ProcessSampler {
  private var previousTraffic: [Int32: (incoming: UInt64, outgoing: UInt64)] = [:]
  private var previousTime: TimeInterval?

  public init() {}

  // Per-process traffic costs a second tool run, so it is read only while the network page is showing.
  public func read(includeNetwork: Bool) -> [ProcessGroup] {
    var rows = Self.parse(Self.run("/bin/ps", ["-Axo", "pid=,ppid=,pcpu=,rss=,comm="]))
    guard includeNetwork else {
      previousTime = nil
      return groupProcesses(rows)
    }

    let now = ProcessInfo.processInfo.systemUptime
    let elapsed = previousTime.map { now - $0 } ?? 0
    let traffic = Self.parseTraffic(
      Self.run("/usr/bin/nettop", ["-P", "-L", "1", "-x", "-n", "-J", "bytes_in,bytes_out"]))
    for index in rows.indices {
      guard let current = traffic[rows[index].pid] else { continue }
      let previous = previousTraffic[rows[index].pid]
      rows[index].downRate = counterRate(previous: previous?.incoming, current: current.incoming, seconds: elapsed)
      rows[index].upRate = counterRate(previous: previous?.outgoing, current: current.outgoing, seconds: elapsed)
    }
    previousTraffic = traffic
    previousTime = now
    return groupProcesses(rows)
  }

  private static func run(_ path: String, _ arguments: [String]) -> String {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return "" }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return String(decoding: data, as: UTF8.self)
  }

  // Each line is `name.pid,bytes_in,bytes_out,`; the name may itself contain dots, so the pid is what follows the last one.
  static func parseTraffic(_ output: String) -> [Int32: (incoming: UInt64, outgoing: UInt64)] {
    var traffic: [Int32: (incoming: UInt64, outgoing: UInt64)] = [:]
    for line in output.split(separator: "\n") {
      let fields = line.split(separator: ",", omittingEmptySubsequences: false)
      guard
        fields.count >= 3,
        let dot = fields[0].lastIndex(of: "."),
        let pid = Int32(fields[0][fields[0].index(after: dot)...]),
        let incoming = UInt64(fields[1]),
        let outgoing = UInt64(fields[2])
      else { continue }
      traffic[pid] = (incoming, outgoing)
    }
    return traffic
  }

  static func parse(_ output: String) -> [ProcessRow] {
    output.split(separator: "\n").compactMap { line in
      let fields = line.split(separator: " ", maxSplits: 4, omittingEmptySubsequences: true)
      guard
        fields.count == 5,
        let pid = Int32(fields[0]),
        let parent = Int32(fields[1]),
        let cpu = Double(fields[2]),
        let residentKilobytes = UInt64(fields[3])
      else { return nil }
      return ProcessRow(
        pid: pid,
        parent: parent,
        path: fields[4].trimmingCharacters(in: .whitespaces),
        cpuPercent: cpu,
        memoryBytes: residentKilobytes * 1024
      )
    }
  }
}
