import AppKit
import Carbon.HIToolbox
import StatMenuCore

// The Carbon hot key API is the one way to take a system-wide shortcut without asking for accessibility access.
@MainActor
final class HotKeyCenter {
  static let shared = HotKeyCenter()

  // True when the system turned the shortcut down, which it does when another app already holds those keys.
  private(set) var isRefused = false
  private var registered: HotKeySpec?
  private var hotKey: EventHotKeyRef?
  private var handlerInstalled = false

  func apply(_ config: Config) {
    let wanted = config.hotkeyEnabled ? HotKeySpec(config.hotkey) : nil
    guard wanted != registered else { return }
    if let hotKey { UnregisterEventHotKey(hotKey) }
    hotKey = nil
    registered = wanted
    isRefused = false
    guard let wanted else { return }

    installHandler()
    var modifiers: UInt32 = 0
    if wanted.command { modifiers |= UInt32(cmdKey) }
    if wanted.option { modifiers |= UInt32(optionKey) }
    if wanted.control { modifiers |= UInt32(controlKey) }
    if wanted.shift { modifiers |= UInt32(shiftKey) }
    let identifier = EventHotKeyID(signature: 0x5354_4D4E, id: 1)
    let status = RegisterEventHotKey(wanted.keyCode, modifiers, identifier, GetApplicationEventTarget(), 0, &hotKey)
    isRefused = status != noErr
  }

  private func installHandler() {
    guard !handlerInstalled else { return }
    handlerInstalled = true
    var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, _ in
        DispatchQueue.main.async { HotKeyCenter.togglePane() }
        return noErr
      },
      1, &pressed, nil, nil)
  }

  static func togglePane() {
    ShortcutPanel.shared.toggle()
  }
}

// The menu bar scene offers no way to open its own window and ignores synthetic clicks, so the shortcut shows the same pane in a panel of its own, hung under the status item.
@MainActor
final class ShortcutPanel {
  static let shared = ShortcutPanel()

  var makeContent: (() -> NSViewController)?
  private var panel: NSPanel?
  private var topLeft = NSPoint.zero
  private var observers: [NSObjectProtocol] = []

  var isOpen: Bool { panel?.isVisible ?? false }

  func toggle() {
    if isOpen { close() } else { open() }
  }

  private func open() {
    guard let makeContent else { return }
    let panel = NSPanel(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 300),
      styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.titleVisibility = .hidden
    panel.titlebarAppearsTransparent = true
    panel.isMovable = false
    panel.level = .popUpMenu
    panel.isReleasedWhenClosed = false
    for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
      panel.standardWindowButton(button)?.isHidden = true
    }
    panel.contentViewController = makeContent()
    self.panel = panel

    topLeft = anchor(width: panel.frame.width)
    panel.setFrameTopLeftPoint(topLeft)
    panel.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)

    let center = NotificationCenter.default
    observers = [
      center.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.close() }
      },
      // A window resizes from its bottom edge; the pane should hang from the menu bar instead.
      center.addObserver(forName: NSWindow.didResizeNotification, object: panel, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated {
          guard let self else { return }
          self.panel?.setFrameTopLeftPoint(self.topLeft)
        }
      },
    ]
  }

  private func close() {
    observers.forEach(NotificationCenter.default.removeObserver)
    observers = []
    panel?.close()
    panel = nil
  }

  private func anchor(width: CGFloat) -> NSPoint {
    let screen = NSScreen.main?.visibleFrame ?? .zero
    let item = NSApp.windows.first { $0.className.contains("StatusBar") && $0.screen == NSScreen.main }?.frame
    let centre = item?.midX ?? screen.maxX - width / 2
    let x = min(max(centre - width / 2, screen.minX + 8), screen.maxX - width - 8)
    return NSPoint(x: x, y: screen.maxY - 4)
  }
}
