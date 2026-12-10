public import Foundation

public enum HistoryRange: String, CaseIterable, Sendable, Identifiable {
  case live, hour, day, week

  public var id: String { rawValue }
}

// Two resolutions keep a week on disk without keeping a week of minutes: one-minute averages for a day, quarter-hour averages for seven.
public struct HistoryStore: Codable, Sendable {
  struct Bucket: Codable, Sendable {
    var slot: Int
    var sum: Double
    var count: Int
  }

  struct Tier: Codable, Sendable {
    var buckets: [Bucket] = []

    mutating func add(_ value: Double, slot: Int, keep: Int) {
      if let last = buckets.last, slot <= last.slot {
        guard slot == last.slot else { return }
        buckets[buckets.count - 1].sum += value
        buckets[buckets.count - 1].count += 1
      } else {
        buckets.append(Bucket(slot: slot, sum: value, count: 1))
      }
      if let first = buckets.firstIndex(where: { $0.slot > slot - keep }), first > 0 {
        buckets.removeFirst(first)
      }
    }
  }

  private static let fineSeconds = 60
  private static let coarseSeconds = 900
  private static let fineKept = 24 * 60
  private static let coarseKept = 7 * 24 * 4

  private var fine: [String: Tier] = [:]
  private var coarse: [String: Tier] = [:]

  public init() {}

  public mutating func record(_ value: Double, series: String, at date: Date) {
    let seconds = Int(date.timeIntervalSince1970)
    fine[series, default: Tier()].add(value, slot: seconds / Self.fineSeconds, keep: Self.fineKept)
    coarse[series, default: Tier()].add(value, slot: seconds / Self.coarseSeconds, keep: Self.coarseKept)
  }

  // Oldest first. A stretch with no samples (asleep, not running) contributes no point rather than a zero.
  public func values(series: String, range: HistoryRange, now: Date) -> [Double] {
    let seconds = Int(now.timeIntervalSince1970)
    switch range {
    case .live:
      return []
    case .hour:
      return means(fine[series], after: seconds / Self.fineSeconds - 60, groupedBy: 1)
    case .day:
      return means(coarse[series], after: seconds / Self.coarseSeconds - 96, groupedBy: 1)
    case .week:
      return means(coarse[series], after: seconds / Self.coarseSeconds - Self.coarseKept, groupedBy: 4)
    }
  }

  private func means(_ tier: Tier?, after oldest: Int, groupedBy size: Int) -> [Double] {
    var result: [Double] = []
    var group: Int?
    var sum = 0.0
    var count = 0
    for bucket in tier?.buckets ?? [] where bucket.slot > oldest {
      if let current = group, current != bucket.slot / size, count > 0 {
        result.append(sum / Double(count))
        sum = 0
        count = 0
      }
      group = bucket.slot / size
      sum += bucket.sum
      count += bucket.count
    }
    if count > 0 { result.append(sum / Double(count)) }
    return result
  }

  public static func load(from url: URL) -> HistoryStore {
    guard let data = try? Data(contentsOf: url) else { return HistoryStore() }
    return (try? PropertyListDecoder().decode(HistoryStore.self, from: data)) ?? HistoryStore()
  }

  public func save(to url: URL) throws {
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try encoder.encode(self).write(to: url, options: .atomic)
  }
}
