import Carbon.HIToolbox
import URLyBirdCore

public enum HotkeyError: Error {
    case invalid(String)
    case unsupportedKey(String)
    case registrationFailed(OSStatus)
}

/// One global hotkey via Carbon `RegisterEventHotKey` (no Accessibility permission needed).
@MainActor
public final class HotkeyCenter {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var nextID: UInt32 = 1
    fileprivate var action: (() -> Void)?

    public init() {}

    /// The event handler holds an unretained pointer to `self`, so it must be
    /// removed before `self` goes away.
    isolated deinit {
        unregister()
    }

    /// Registers `hotkey` and only then drops the previous one, so a shortcut
    /// that's invalid or taken leaves the old one working.
    public func register(_ hotkey: Hotkey, action: @escaping () -> Void) throws {
        if let problem = hotkey.problem { throw HotkeyError.invalid(problem) }
        guard let keyCode = Self.keyCodes[hotkey.key.lowercased()] else { throw HotkeyError.unsupportedKey(hotkey.key) }
        installHandlerIfNeeded()

        var newRef: EventHotKeyRef?
        let id = EventHotKeyID(signature: OSType(0x5552_4C42), id: nextID) // 'URLB'
        nextID += 1
        let status = RegisterEventHotKey(UInt32(keyCode), Self.carbonModifiers(hotkey.modifiers), id, GetApplicationEventTarget(), 0, &newRef)
        guard status == noErr, let newRef else { throw HotkeyError.registrationFailed(status) }

        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = newRef
        self.action = action
    }

    public func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
        action = nil
    }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let center = Unmanaged<HotkeyCenter>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { MainActor.assumeIsolated { center.action?() } }
            return noErr
        }, 1, &spec, me, &handlerRef)
    }

    static func carbonModifiers(_ modifiers: [Modifier]) -> UInt32 {
        modifiers.reduce(0) { result, m in
            switch m {
            case .command: result | UInt32(cmdKey)
            case .option: result | UInt32(optionKey)
            case .control: result | UInt32(controlKey)
            case .shift: result | UInt32(shiftKey)
            }
        }
    }

    static let keyCodes: [String: Int] = [
        "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E, "f": kVK_ANSI_F,
        "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J, "k": kVK_ANSI_K, "l": kVK_ANSI_L,
        "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O, "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R,
        "s": kVK_ANSI_S, "t": kVK_ANSI_T, "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X,
        "y": kVK_ANSI_Y, "z": kVK_ANSI_Z,
        "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3, "4": kVK_ANSI_4,
        "5": kVK_ANSI_5, "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8, "9": kVK_ANSI_9,
    ]
}
