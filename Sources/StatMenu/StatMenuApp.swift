import AppKit
import SwiftUI

struct StatMenuApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
  private let monitor = Monitor(settings: SettingsStore())
  private let navigator = Navigator()

  var body: some Scene {
    MenuBarExtra {
      PaneView()
        .environment(monitor)
        .environment(monitor.settings)
        .environment(navigator)
    } label: {
      let items = monitor.menuBarItems
      if items.isEmpty {
        Image(systemName: "gauge.with.dots.needle.33percent")
      } else {
        Image(nsImage: MenuBarImage.render(items))
      }
    }
    .menuBarExtraStyle(.window)
  }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.accessory)
  }
}
