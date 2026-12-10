import Foundation

public struct ProcessRow: Sendable {
  public var pid: Int32
  public var parent: Int32
  public var path: String
  public var cpuPercent: Double
  public var memoryBytes: UInt64
  public var downRate: Double = 0
  public var upRate: Double = 0

  public init(pid: Int32, parent: Int32, path: String, cpuPercent: Double, memoryBytes: UInt64) {
    self.pid = pid
    self.parent = parent
    self.path = path
    self.cpuPercent = cpuPercent
    self.memoryBytes = memoryBytes
  }
}

public struct ProcessGroup: Sendable, Identifiable, Equatable {
  public var name: String
  public var launcher: String?
  public var executables: [String]
  public var bundlePath: String?
  public var pids: [Int32] = []
  public var cpuPercent: Double = 0
  public var memoryBytes: UInt64 = 0
  public var downRate: Double = 0
  public var upRate: Double = 0

  public var count: Int { pids.count }
  public var id: String { "\(bundlePath ?? name)|\(launcher ?? "")" }
}

// Deliberately short: only daemons that regularly top the list under a name that says nothing about what they do.
private let daemonNames: [String: String] = [
  "kernel_task": "macOS kernel",
  "WindowServer": "Window server (display)",
  "mds": "Spotlight indexing",
  "mds_stores": "Spotlight indexing",
  "mdworker": "Spotlight indexing",
  "mdworker_shared": "Spotlight indexing",
  "corespotlightd": "Spotlight indexing",
  "bird": "iCloud Drive sync",
  "cloudd": "iCloud sync",
  "fileproviderd": "Cloud file sync",
  "photoanalysisd": "Photos analysis",
  "photolibraryd": "Photos library",
  "mediaanalysisd": "Media analysis",
  "backupd": "Time Machine backup",
  "softwareupdated": "Software Update",
  "XProtectRemediator": "Malware scan (XProtect)",
  "XprotectService": "Malware scan (XProtect)",
  "syspolicyd": "Gatekeeper checks",
  "trustd": "Certificate checks",
  "coreaudiod": "Audio",
  "mDNSResponder": "DNS lookups",
  "com.apple.WebKit.WebContent": "Web content (WebKit)",
  "com.apple.WebKit.Networking": "Web networking (WebKit)",
  "com.apple.WebKit.GPU": "Web graphics (WebKit)",
  "com.apple.Virtualization.VirtualMachine": "Virtual machine",
]

// Helpers ship nested inside their app, so the outermost bundle in the path is the app the user would recognise.
func owningBundle(of path: String) -> String? {
  guard path.hasPrefix("/") else { return nil }
  var prefix = ""
  for component in path.split(separator: "/") {
    prefix += "/" + component
    if component.hasSuffix(".app") { return prefix }
  }
  return nil
}

private func bundleName(_ bundlePath: String) -> String {
  String((bundlePath as NSString).lastPathComponent.dropLast(4))
}

public func groupProcesses(_ rows: [ProcessRow]) -> [ProcessGroup] {
  let byPID = Dictionary(rows.map { ($0.pid, $0) }) { first, _ in first }

  func launcherBundle(of row: ProcessRow) -> String? {
    var current = row
    for _ in 0..<32 {
      guard current.parent > 1, let parent = byPID[current.parent] else { return nil }
      if let bundle = owningBundle(of: parent.path) { return bundle }
      current = parent
    }
    return nil
  }

  var groups: [String: ProcessGroup] = [:]
  var order: [String] = []
  for row in rows {
    let executable = (row.path as NSString).lastPathComponent
    var group: ProcessGroup
    if let bundle = owningBundle(of: row.path) {
      group = ProcessGroup(name: bundleName(bundle), executables: [], bundlePath: bundle)
    } else {
      group = ProcessGroup(
        name: daemonNames[executable] ?? executable,
        launcher: launcherBundle(of: row).map(bundleName),
        executables: [])
    }
    if let existing = groups[group.id] {
      group = existing
    } else {
      order.append(group.id)
    }
    group.pids.append(row.pid)
    group.cpuPercent += row.cpuPercent
    group.memoryBytes += row.memoryBytes
    group.downRate += row.downRate
    group.upRate += row.upRate
    if !group.executables.contains(executable) { group.executables.append(executable) }
    groups[group.id] = group
  }
  return order.compactMap { groups[$0] }
}
