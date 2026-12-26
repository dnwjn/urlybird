import Testing
import URLyBirdCore
@testable import URLyBirdPlatform

@Suite struct HotkeyCenterTests {
    /// Every key Settings accepts must have a key code, or registering it would fail.
    @MainActor @Test func everyAllowedKeyHasAKeyCode() {
        #expect(Set(HotkeyCenter.keyCodes.keys) == Hotkey.allowedKeys)
    }

    @MainActor @Test func invalidHotkeyIsRefusedBeforeRegistering() {
        let center = HotkeyCenter()
        #expect(throws: HotkeyError.self) { try center.register(Hotkey(key: "l", modifiers: [.shift])) {} }
        #expect(throws: HotkeyError.self) { try center.register(Hotkey(key: "é", modifiers: [.option])) {} }
        #expect(throws: HotkeyError.self) { try center.register(Hotkey(key: "l", modifiers: [.command])) {} }
    }
}
