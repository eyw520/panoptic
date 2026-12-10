import AppKit
import SwiftUI

struct StatMenuApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
  private let monitor = Monitor(settings: SettingsStore())
  private let navigator = Navigator()
  private let loginItem = LoginItem()

  init() {
    let pane = pane
    ShortcutPanel.shared.makeContent = {
      let controller = NSHostingController(rootView: pane)
      controller.sizingOptions = .preferredContentSize
      return controller
    }
    HotKeyCenter.shared.apply(monitor.settings.config)
  }

  private var pane: some View {
    PaneView()
      .environment(monitor)
      .environment(monitor.settings)
      .environment(navigator)
      .environment(loginItem)
  }

  var body: some Scene {
    MenuBarExtra {
      pane
    } label: {
      if let image = monitor.menuBarImage {
        Image(nsImage: image)
      } else {
        Image(systemName: "gauge.with.dots.needle.33percent")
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
