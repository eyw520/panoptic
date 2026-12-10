import Foundation

public func formatBytes(_ bytes: Double, units: ByteUnits) -> String {
  let base: Double = units == .binary ? 1024 : 1000
  let labels =
    units == .binary
    ? ["B", "KiB", "MiB", "GiB", "TiB", "PiB"]
    : ["B", "kB", "MB", "GB", "TB", "PB"]
  var value = max(bytes, 0)
  var index = 0
  while value >= base, index < labels.count - 1 {
    value /= base
    index += 1
  }
  let digits = index == 0 || value >= 100 ? 0 : 1
  return String(format: "%.\(digits)f %@", value, labels[index])
}

public func formatBytes(_ bytes: UInt64, units: ByteUnits) -> String {
  formatBytes(Double(bytes), units: units)
}

public func formatRate(_ bytesPerSecond: Double, units: ByteUnits) -> String {
  formatBytes(bytesPerSecond, units: units) + "/s"
}

// The menu bar reserves four characters, so the unit is one letter and steps up before a fourth digit would appear, in binary units too.
public func formatCompactBytes(_ bytes: Double, units: ByteUnits) -> String {
  let base: Double = units == .binary ? 1024 : 1000
  let labels = ["B", "K", "M", "G", "T", "P"]
  var value = max(bytes, 0)
  var index = 0
  while value >= 999.5, index < labels.count - 1 {
    value /= base
    index += 1
  }
  let digits = index == 0 || value >= 9.95 ? 0 : 1
  return String(format: "%.\(digits)f%@", value, labels[index])
}

public func formatPercent(_ fraction: Double) -> String {
  String(format: "%.0f%%", min(max(fraction, 0), 1) * 100)
}
