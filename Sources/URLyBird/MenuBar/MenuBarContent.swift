import AppKit
import SwiftUI
import URLyBirdCore

struct MenuBarContent: View {
    let model: AppModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        if let error = model.configStore.loadError {
            Text("Config error — using last good version")
            Text(error)
            Divider()
        }
        if let error = model.hotkeyError {
            Text(error)
            Divider()
        }

        let recent = model.historyStore.history.recent(10)
        if !recent.isEmpty {
            Section("Recent") {
                ForEach(recent) { entry in
                    Menu(Self.title(entry.refined)) {
                        Button("Open in...") { model.reopen(entry) }
                        Button("Copy Link") { Self.copy(entry.refined) }
                        if entry.original != entry.refined {
                            Button("Copy Original Link") { Self.copy(entry.original) }
                        }
                    }
                }
            }
            Divider()
        }

        Button("Open Palette") { model.showPalette() }
            .keyboardShortcut(Self.shortcutKey(model.config.paletteHotkey), modifiers: Self.shortcutModifiers(model.config.paletteHotkey))
        Button("Settings...") {
            NSApp.activate()
            openSettings()
        }
        .keyboardShortcut(",")
        Button("Rescan Browsers") { model.rescan() }
        Divider()
        Button("Quit URLy Bird") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    static func title(_ url: URL) -> String {
        var s = (url.host ?? "") + url.path
        if s.hasPrefix("www.") { s.removeFirst(4) }
        return s.count > 50 ? String(s.prefix(49)) + "..." : s
    }

    static func copy(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
    }

    static func shortcutKey(_ hotkey: Hotkey) -> KeyEquivalent {
        KeyEquivalent(hotkey.key.first ?? "l")
    }

    static func shortcutModifiers(_ hotkey: Hotkey) -> EventModifiers {
        hotkey.modifiers.reduce(into: EventModifiers()) { result, m in
            switch m {
            case .command: result.insert(.command)
            case .option: result.insert(.option)
            case .control: result.insert(.control)
            case .shift: result.insert(.shift)
            }
        }
    }
}
