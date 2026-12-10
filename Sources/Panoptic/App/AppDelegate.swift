import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var controller: StatusItemController?
  private var signalSources: [any DispatchSourceSignal] = []

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.accessory)
    controller = StatusItemController()
    quitCleanly(on: [SIGTERM, SIGINT])
  }

  func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

  // A signal ends the process before anything is saved; turning it into an ordinary quit lets the chart history reach disk when the app is stopped or replaced.
  private func quitCleanly(on signals: [Int32]) {
    for number in signals {
      signal(number, SIG_IGN)
      let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
      source.setEventHandler { MainActor.assumeIsolated { NSApp.terminate(nil) } }
      source.resume()
      signalSources.append(source)
    }
  }
}
