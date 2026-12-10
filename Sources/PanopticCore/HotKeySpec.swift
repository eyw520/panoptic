import Foundation

public struct HotKeySpec: Equatable, Sendable {
  public var keyCode: UInt32
  public var command = false
  public var option = false
  public var control = false
  public var shift = false
  public var key: String

  private static let keyCodes: [String: UInt32] = [
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13,
    "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26,
    "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
  ]

  // Written as modifiers and one key joined by `+`, e.g. `ctrl+opt+cmd+s`. A shortcut with no modifier is refused: it would swallow ordinary typing.
  public init?(_ text: String) {
    var code: UInt32?
    var name = ""
    for part in text.lowercased().split(separator: "+").map({ $0.trimmingCharacters(in: .whitespaces) }) {
      switch part {
      case "cmd", "command": command = true
      case "opt", "option", "alt": option = true
      case "ctrl", "control": control = true
      case "shift": shift = true
      default:
        guard code == nil, let match = Self.keyCodes[part] else { return nil }
        code = match
        name = part
      }
    }
    guard let code, command || option || control else { return nil }
    keyCode = code
    key = name
  }

  public var symbols: String {
    (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "") + (command ? "⌘" : "") + key.uppercased()
  }
}
