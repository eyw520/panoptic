import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var controller: StatusItemController?

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.accessory)
    controller = StatusItemController()
  }

  func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}
