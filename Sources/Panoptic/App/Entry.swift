import AppKit
import PanopticCore

@main
enum Entry {
  @MainActor
  static func main() {
    let arguments = CommandLine.arguments
    if let flag = arguments.firstIndex(of: "--render"), arguments.indices.contains(flag + 1) {
      renderPreview(to: arguments[flag + 1])
    } else if let flag = arguments.firstIndex(of: "--icon-set"), arguments.indices.contains(flag + 1) {
      AppIcon.writeIconSet(to: arguments[flag + 1])
    } else if let flag = arguments.firstIndex(of: "--login-item") {
      let loginItem = LoginItem()
      if arguments.indices.contains(flag + 1) { loginItem.set(arguments[flag + 1] == "on") }
      print(loginItem.isEnabled ? "on" : "off", loginItem.problem ?? "")
    } else if arguments.contains("--snapshot") {
      printSnapshot()
    } else {
      runApp()
    }
  }

  // The app runs without a SwiftUI scene: every scene type brings a window of its own, and the settings one reopened empty on each launch.
  @MainActor
  private static func runApp() {
    let delegate = AppDelegate()
    let app = NSApplication.shared
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }

  // Rates need two readings, so the snapshot waits one second between them.
  private static func printSnapshot() {
    let sampler = SystemSampler()
    _ = sampler.sample()
    Thread.sleep(forTimeInterval: 1)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    guard let data = try? encoder.encode(sampler.sample()) else { exit(1) }
    print(String(decoding: data, as: UTF8.self))
  }
}
