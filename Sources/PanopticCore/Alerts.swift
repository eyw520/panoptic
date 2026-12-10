public import Foundation

public enum AlertMetric: String, Codable, CaseIterable, Sendable {
  case cpu, memory, storage, battery

  // Battery is the one metric where running low, not high, is the problem.
  public var firesAbove: Bool { self != .battery }
}

public struct AlertRule: Codable, Equatable, Sendable, Identifiable {
  public var metric: AlertMetric
  public var isEnabled: Bool
  public var threshold: Double
  public var sustainSeconds: Double

  public var id: String { metric.rawValue }

  public static let thresholdRange = 5.0...100.0
  public static let defaults = [
    AlertRule(metric: .cpu, isEnabled: false, threshold: 90, sustainSeconds: 120),
    AlertRule(metric: .memory, isEnabled: false, threshold: 90, sustainSeconds: 60),
    AlertRule(metric: .storage, isEnabled: false, threshold: 90, sustainSeconds: 0),
    AlertRule(metric: .battery, isEnabled: false, threshold: 20, sustainSeconds: 0),
  ]

  public init(metric: AlertMetric, isEnabled: Bool, threshold: Double, sustainSeconds: Double) {
    self.metric = metric
    self.isEnabled = isEnabled
    self.threshold = threshold
    self.sustainSeconds = sustainSeconds
  }

  // One rule per metric: stored rules override the default for their metric, and anything unrecognised is dropped.
  static func resolve(_ stored: [StoredRule]) -> [AlertRule] {
    defaults.map { fallback in
      guard let match = stored.first(where: { $0.metric == fallback.metric.rawValue }) else { return fallback }
      let threshold = match.threshold ?? fallback.threshold
      return AlertRule(
        metric: fallback.metric,
        isEnabled: match.isEnabled ?? fallback.isEnabled,
        threshold: min(max(threshold, thresholdRange.lowerBound), thresholdRange.upperBound),
        sustainSeconds: max(match.sustainSeconds ?? fallback.sustainSeconds, 0)
      )
    }
  }
}

struct StoredRule: Decodable {
  var metric: String
  var isEnabled: Bool?
  var threshold: Double?
  var sustainSeconds: Double?
}

// A rule fires once when its condition has held for the whole sustain period, then stays quiet until the reading has clearly recovered.
public struct AlertEngine: Sendable {
  private static let recoveryMargin = 5.0

  private var breachedSince: [String: TimeInterval] = [:]
  private var fired: Set<String> = []

  public init() {}

  public mutating func evaluate(
    _ rules: [AlertRule], readings: [AlertMetric: Double], at time: TimeInterval
  ) -> [AlertRule] {
    var firing: [AlertRule] = []
    for rule in rules {
      guard rule.isEnabled, let value = readings[rule.metric] else {
        breachedSince[rule.id] = nil
        fired.remove(rule.id)
        continue
      }
      let above = rule.metric.firesAbove
      let breached = above ? value >= rule.threshold : value <= rule.threshold
      let recovered =
        above ? value < rule.threshold - Self.recoveryMargin : value > rule.threshold + Self.recoveryMargin
      if breached {
        let since = breachedSince[rule.id] ?? time
        breachedSince[rule.id] = since
        if time - since >= rule.sustainSeconds, !fired.contains(rule.id) {
          fired.insert(rule.id)
          firing.append(rule)
        }
      } else {
        breachedSince[rule.id] = nil
        if recovered { fired.remove(rule.id) }
      }
    }
    return firing
  }
}
