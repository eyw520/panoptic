import Foundation

public actor ProcessSampler {
  private var previousTraffic: [Int32: (incoming: UInt64, outgoing: UInt64)] = [:]
  private var previousTime: TimeInterval?

  public init() {}

  // Reads stop while the pane is closed; a rate measured across that gap would average hours, so an old baseline is dropped.
  private let baselineLifetime: TimeInterval = 15

  public func read() -> [ProcessGroup] {
    var rows = Self.parse(Self.run("/bin/ps", ["-Axo", "pid=,ppid=,pcpu=,rss=,comm="]))
    let now = ProcessInfo.processInfo.systemUptime
    var elapsed = previousTime.map { now - $0 } ?? 0
    if elapsed > baselineLifetime {
      previousTraffic = [:]
      elapsed = 0
    }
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
