import Testing
import URLyBirdCore
@testable import URLyBirdPlatform

@Suite struct HotkeyCenterTests {
    /// Every key Settings accepts must have a key code, or registering it would fail.
    @MainActor @Test func everyAllowedKeyHasAKeyCode() {
        #expect(Set(HotkeyCenter.keyCodes.keys) == Hotkey.allowedKeys)
    }

    /// A rarely used combination, so the test doesn't collide with a real shortcut.
    static let probe = Hotkey(key: "q", modifiers: [.control, .option, .shift, .command])

    @MainActor @Test func releasingTheCenterUnregistersItsHotkey() throws {
        var first: HotkeyCenter? = HotkeyCenter()
        try first?.register(Self.probe) {}
        let second = HotkeyCenter()
        #expect(throws: HotkeyError.self) { try second.register(Self.probe) {} } // still taken by `first`
        first = nil
        #expect(throws: Never.self) { try second.register(Self.probe) {} }
        second.unregister()
    }

    @MainActor @Test func invalidHotkeyIsRefusedBeforeRegistering() {
        let center = HotkeyCenter()
        #expect(throws: HotkeyError.self) { try center.register(Hotkey(key: "l", modifiers: [.shift])) {} }
        #expect(throws: HotkeyError.self) { try center.register(Hotkey(key: "é", modifiers: [.option])) {} }
        #expect(throws: HotkeyError.self) { try center.register(Hotkey(key: "l", modifiers: [.command])) {} }
    }
}
