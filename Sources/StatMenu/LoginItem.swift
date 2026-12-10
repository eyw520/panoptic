import Foundation
import Observation
import ServiceManagement

// The system only registers a login item for a real app bundle, so the switch is inert for a bare `swift run` binary.
@MainActor
@Observable
final class LoginItem {
  let isAvailable = Bundle.main.bundleIdentifier != nil
  private(set) var isEnabled = false
  private(set) var problem: String?

  init() {
    refresh()
  }

  func set(_ enabled: Bool) {
    guard isAvailable else { return }
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      problem = nil
    } catch {
      problem = error.localizedDescription
    }
    refresh()
  }

  private func refresh() {
    isEnabled = isAvailable && SMAppService.mainApp.status == .enabled
  }
}
