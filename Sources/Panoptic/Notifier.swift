import Foundation
import PanopticCore
import UserNotifications

// Notifications belong to an app bundle; asking the system for them from a bare binary aborts the process.
enum Notifier {
  static var isAvailable: Bool { Bundle.main.bundleIdentifier != nil }

  static func requestPermission() {
    guard isAvailable else { return }
    Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
  }

  static func post(title: String, body: String) {
    guard isAvailable else { return }
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
    Task {
      _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
      try? await UNUserNotificationCenter.current().add(request)
    }
  }
}

extension AlertRule {
  var subject: String {
    switch metric {
    case .cpu: "CPU"
    case .memory: "Memory"
    case .storage: "Storage"
    case .battery: "Battery"
    }
  }

  var summary: String {
    "\(subject) \(metric.firesAbove ? "above" : "below") \(Int(threshold))%"
  }

  var sustainLabel: String {
    switch sustainSeconds {
    case ..<1: "straight away"
    case ..<60: "for \(Int(sustainSeconds)) s"
    default: "for \(Int(sustainSeconds / 60)) min"
    }
  }
}
