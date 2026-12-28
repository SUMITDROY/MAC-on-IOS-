import Carbon.HIToolbox
import Cocoa

struct Input: Decodable {
  enum Kind: String, Decodable {
    case click, right, text, ping, move, scroll, key, relative, tap, secondary, phoneSound,
      macSound, phoneMic, macMic, phoneCamera, macCamera
  }
  let kind: Kind
  let x, y: Double?
  let text: String?
  let delta: Int?
  let width, height, rtt: Int?
  var receiverReport: String? {
    guard kind == .ping, let width, let height, (1...16384).contains(width),
      (1...16384).contains(height)
    else { return nil }
    var line = "Received · \(width) × \(height)"
    if let rtt, (0...60000).contains(rtt) { line += " · \(rtt) ms RTT" }
    return line
  }
  enum Key: String, Decodable {
    case enter, delete, esc, tab, left, right, up, down
    var code: CGKeyCode {
      switch self {
      case .enter: 36
      case .delete: 51
      case .esc: 53
      case .tab: 48
      case .left: 123
      case .right: 124
      case .up: 126
      case .down: 125
      }
    }
  }
  let key: Key?
  func point(in rect: CGRect) -> CGPoint? {
    guard let x, let y, (0...1).contains(x), (0...1).contains(y) else { return nil }
    return CGPoint(x: rect.minX + x * (rect.width - 1), y: rect.minY + y * (rect.height - 1))
  }
  @MainActor func apply() {
    guard AXIsProcessTrusted(), !IsSecureEventInputEnabled() else { return }
    switch kind {
    case .ping, .phoneMic, .macMic, .phoneCamera, .macCamera, .phoneSound, .macSound: return
    case .key:
      guard let key else { return }
      for down in [true, false] {
        CGEvent(keyboardEventSource: nil, virtualKey: key.code, keyDown: down)?.post(
          tap: .cghidEventTap)
      }
    case .scroll:
      guard let delta, (-200...200).contains(delta) else { return }
      CGEvent(
        scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: Int32(delta), wheel2: 0,
        wheel3: 0)?.post(tap: .cghidEventTap)
    case .relative:
      guard let x, let y, abs(x) <= 500, abs(y) <= 500, let current = CGEvent(source: nil)?.location
      else { return }
      let bounds = CGDisplayBounds(CGMainDisplayID())
      let target = CGPoint(
        x: min(bounds.maxX - 1, max(bounds.minX, current.x + x)),
        y: min(bounds.maxY - 1, max(bounds.minY, current.y + y)))
      CGEvent(
        mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: target,
        mouseButton: .left)?.post(tap: .cghidEventTap)
    case .move:
      guard let p = point(in: CGDisplayBounds(CGMainDisplayID())) else { return }
      CGEvent(
        mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)?
        .post(tap: .cghidEventTap)
    case .click, .right, .tap, .secondary:
      guard
        let p = (kind == .tap || kind == .secondary)
          ? CGEvent(source: nil)?.location : point(in: CGDisplayBounds(CGMainDisplayID()))
      else { return }
      let right = kind == .right || kind == .secondary
      for down in [true, false] {
        let type: CGEventType =
          right ? (down ? .rightMouseDown : .rightMouseUp) : (down ? .leftMouseDown : .leftMouseUp)
        CGEvent(
          mouseEventSource: nil, mouseType: type, mouseCursorPosition: p,
          mouseButton: right ? .right : .left)?.post(tap: .cghidEventTap)
      }
    case .text:
      guard let text, !text.isEmpty, text.utf16.count <= 20 else { return }
      let units = Array(text.utf16)
      for down in [true, false] {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)
        event?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        event?.post(tap: .cghidEventTap)
      }
    }
  }
}
