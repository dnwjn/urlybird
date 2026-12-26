import AppKit
import URLyBirdCore

/// Hands key presses and clicks in this app to a control before anything else
/// sees them, so a recorder can swallow ⌘W or Esc. Only one runs at a time.
@MainActor final class KeyListener {
    enum Event {
        case key(code: UInt16, character: String, modifiers: Set<Modifier>)
        case modifiers(Set<Modifier>)
        case click
    }

    private var monitor: Any?
    var isRunning: Bool { monitor != nil }

    /// `handler` returns true to swallow the event.
    func start(_ handler: @escaping (Event) -> Bool) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown]) { event in
            let mods = Modifier.set(from: event.modifierFlags)
            let swallow: Bool = switch event.type {
            case .keyDown:
                // Base character without modifiers, so ⌥P reads as "p", not "π".
                event.isARepeat || handler(.key(code: event.keyCode, character: event.characters(byApplyingModifiers: []) ?? "", modifiers: mods))
            case .flagsChanged: handler(.modifiers(mods))
            default: handler(.click)
            }
            return swallow ? nil : event
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    static let escape: UInt16 = 53
    static let delete: UInt16 = 51
    static let forwardDelete: UInt16 = 117
}

extension Modifier {
    static func set(from flags: NSEvent.ModifierFlags) -> Set<Modifier> {
        var set = Set<Modifier>()
        if flags.contains(.command) { set.insert(.command) }
        if flags.contains(.option) { set.insert(.option) }
        if flags.contains(.control) { set.insert(.control) }
        if flags.contains(.shift) { set.insert(.shift) }
        return set
    }
}
