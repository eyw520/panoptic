import AppKit
import Carbon.HIToolbox
import PanopticCore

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

  var onPress: (() -> Void)?

  static func togglePane() {
    shared.onPress?()
  }
}
