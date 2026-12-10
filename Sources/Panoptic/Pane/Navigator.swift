import PanopticCore
import SwiftUI

enum Route: Hashable {
  case overview
  case detail(ModuleID)
  case settings
}

// Navigation lives in an observable object because view-local state needs a compiler plugin that only the full IDE ships.
@MainActor
@Observable
final class Navigator {
  private(set) var route: Route
  private(set) var isDrillingIn = true
  var pageHeight: CGFloat?
  var settingsTab: SettingsTab = .modules
  var draggedModule: ModuleID?

  init(route: Route = .overview) {
    self.route = route
  }

  // The direction is published one turn before the route, so the page being removed already carries the matching exit edge.
  func go(to destination: Route) {
    guard destination != route else { return }
    isDrillingIn = destination != .overview
    Task {
      withAnimation(.snappy(duration: 0.28)) { route = destination }
    }
  }
}
