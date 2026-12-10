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
    panel.hasShadow = false

    let margin = PaneCanvas.margin
    let pane = PaneCanvas()
      .environment(monitor)
      .environment(monitor.settings)
      .environment(navigator)
      .environment(loginItem)
    let content = NSHostingController(rootView: pane)
    content.sizingOptions = []
    panel.contentViewController = content
    let screen = (statusItem.button?.window?.screen ?? NSScreen.main)?.visibleFrame ?? .zero
    panel.setContentSize(NSSize(width: PaneView.width + margin * 2, height: max(screen.height - 2, 200)))
    panel.paneFrame = { [weak panel, navigator] in
      let canvas = panel?.frame.size ?? .zero
      let height = navigator.pageHeight ?? canvas.height
      return NSRect(x: margin, y: canvas.height - height, width: PaneView.width, height: height)
    }
    panel.onClickOutside = { [weak self] in self?.closePane() }
    self.panel = panel

    let corner = anchor(width: PaneView.width)
    panel.setFrameTopLeftPoint(NSPoint(x: corner.x - margin, y: corner.y))
    panel.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    monitor.paneDidOpen()

    observers = [
      NotificationCenter.default.addObserver(
        forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.closePane() }
      }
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
  var paneFrame: () -> NSRect = { .zero }
  var onClickOutside: () -> Void = {}

  override var canBecomeKey: Bool { true }

  // The window is taller than the pane it shows; a click that reaches its empty part is a click away from the pane.
  override func sendEvent(_ event: NSEvent) {
    let isClick = event.type == .leftMouseDown || event.type == .rightMouseDown
    if isClick, !paneFrame().contains(event.locationInWindow) {
      onClickOutside()
    } else {
      super.sendEvent(event)
    }
  }
}

// The window never changes size: it is a transparent canvas as tall as the screen allows, and the pane inside it grows and shrinks with the page. Resizing the window itself can only jump, not animate with the page change.
struct PaneCanvas: View {
  static let margin: CGFloat = 28
  private static let shape = RoundedRectangle(cornerRadius: 10)

  var body: some View {
    PaneView()
      .background(PaneBackground())
      .clipShape(Self.shape)
      .background(shadow)
      .padding(.horizontal, Self.margin)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
  }

  // The window's own shadow would follow the canvas, not the pane, so the pane draws one; its inside is cut away so nothing shows through the translucent background.
  private var shadow: some View {
    Self.shape
      .fill(.black.opacity(0.4))
      .blur(radius: 12)
      .offset(y: 5)
      .mask {
        Rectangle()
          .padding(-Self.margin)
          .overlay { Self.shape.blendMode(.destinationOut) }
          .compositingGroup()
      }
  }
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
