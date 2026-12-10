import AppKit
import Observation
import SwiftUI

// The app owns its status item and pane window. The system's menu bar scene sizes and places its own window, which left the pane floating in a window taller than its content and gave the shortcut nothing to open.
@MainActor
final class StatusItemController: NSObject {
  let monitor = Monitor(settings: SettingsStore())
  let navigator = Navigator()
  let loginItem = LoginItem()

  private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private var panel: NSPanel?
  private var observers: [any NSObjectProtocol] = []
  private var closedAt: TimeInterval = 0

  override init() {
    super.init()
    statusItem.button?.target = self
    statusItem.button?.action = #selector(togglePane)
    statusItem.button?.imagePosition = .imageOnly
    trackImage()
    HotKeyCenter.shared.onPress = { [weak self] in self?.togglePane() }
    HotKeyCenter.shared.apply(monitor.settings.config)
  }

  // Redraws the status item whenever anything the image reads has changed, then waits for the next change.
  private func trackImage() {
    withObservationTracking {
      statusItem.button?.image =
        monitor.menuBarImage
        ?? NSImage(systemSymbolName: "gauge.with.dots.needle.33percent", accessibilityDescription: "Panoptic")
    } onChange: { [weak self] in
      Task { @MainActor in self?.trackImage() }
    }
  }

  // Clicking the status item while the pane is open first takes key focus away, which closes it; without the pause that same click would open it again.
  @objc func togglePane() {
    if panel != nil {
      closePane()
    } else if ProcessInfo.processInfo.systemUptime - closedAt > 0.25 {
      openPane()
    }
  }

  private func openPane() {
    let panel = KeyPanel(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 300),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.isMovable = false
    panel.level = .popUpMenu
    panel.isReleasedWhenClosed = false
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true

    let pane = PaneView()
      .frame(maxHeight: .infinity, alignment: .top)
      .background(PaneBackground())
      .clipShape(RoundedRectangle(cornerRadius: 10))
      .environment(monitor)
      .environment(monitor.settings)
      .environment(navigator)
      .environment(loginItem)
    let content = NSHostingController(rootView: pane)
    content.sizingOptions = .preferredContentSize
    panel.contentViewController = content
    self.panel = panel

    panel.setFrameTopLeftPoint(anchor(width: PaneView.width))
    panel.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    monitor.paneDidOpen()

    let center = NotificationCenter.default
    observers = [
      center.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.closePane() }
      },
      // A window resizes from its bottom-left corner and starts with no width; the pane is put back under the middle of the status item each time.
      center.addObserver(forName: NSWindow.didResizeNotification, object: panel, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated {
          guard let self, let panel = self.panel else { return }
          panel.setFrameTopLeftPoint(self.anchor(width: panel.frame.width))
        }
      },
    ]
  }

  private func closePane() {
    observers.forEach(NotificationCenter.default.removeObserver)
    observers = []
    panel?.close()
    panel = nil
    closedAt = ProcessInfo.processInfo.systemUptime
  }

  private func anchor(width: CGFloat) -> NSPoint {
    let item = statusItem.button?.window
    let screen = (item?.screen ?? NSScreen.main)?.visibleFrame ?? .zero
    let centre = item?.frame.midX ?? screen.maxX - width / 2
    let x = min(max(centre - width / 2, screen.minX + 8), screen.maxX - width - 8)
    return NSPoint(x: x, y: screen.maxY - 2)
  }
}

// A title bar would add its own inset above the content, so the pane is a bare panel that is still allowed to take key focus.
final class KeyPanel: NSPanel {
  override var canBecomeKey: Bool { true }
}

struct PaneBackground: NSViewRepresentable {
  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = .popover
    view.blendingMode = .behindWindow
    view.state = .active
    return view
  }

  func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
