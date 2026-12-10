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
  private(set) var pageHeight: CGFloat?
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
      withAnimation(Self.motion) { route = destination }
    }
  }

  private static let motion = Animation.snappy(duration: 0.3)

  // The pane's height follows the page on the same curve as the page change, so the two move as one; the first height has nothing to move from.
  func fit(height: CGFloat) {
    guard height != pageHeight else { return }
    if pageHeight == nil {
      pageHeight = height
    } else {
      withAnimation(Self.motion) { pageHeight = height }
    }
  }
}
