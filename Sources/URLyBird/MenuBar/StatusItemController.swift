import AppKit
import os
import URLyBirdCore

/// The bird in the menu bar, with quick actions and recent links. Shown or
/// hidden as `showMenuBarItem` in the config says; the menu is rebuilt each
/// time it opens, so it's always current.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private weak var model: AppModel?
    private var item: NSStatusItem?
    private let logger = Logger(subsystem: "dev.urlybird.URLyBird", category: "app")

    init(model: AppModel) {
        self.model = model
    }

    /// Follows the setting from now on.
    func start() {
        guard let model else { return }
        let (show, error) = withObservationTracking {
            (model.config.showMenuBarItem, model.configStore.loadError)
        } onChange: { [weak self] in
            Task { @MainActor in self?.start() }
        }
        setVisible(show)
        updateIcon(error: error)
    }

    /// A broken config.json is easy to miss inside the menu, so the icon changes too.
    private func updateIcon(error: String?) {
        guard let button = item?.button else { return }
        if let error {
            button.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "URLy Bird: config error")
            button.toolTip = "URLy Bird: \(error). Using the last good version."
        } else {
            button.image = NSImage(systemSymbolName: "bird", accessibilityDescription: "URLy Bird")
            button.toolTip = "URLy Bird"
        }
    }

    private func setVisible(_ show: Bool) {
        if show, item == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = NSImage(systemSymbolName: "bird", accessibilityDescription: "URLy Bird")
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            self.item = item
            logger.notice("menu bar item shown")
        } else if !show, let item {
            NSStatusBar.system.removeStatusItem(item)
            self.item = nil
            logger.notice("menu bar item hidden")
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let model else { return }
        menu.removeAllItems()

        if let error = model.configStore.loadError {
            menu.addItem(.disabled("Config error, using the last good version"))
            menu.addItem(.disabled(error))
            menu.addItem(.separator())
        }
        if let error = model.hotkeyError {
            menu.addItem(.disabled(error))
            menu.addItem(.separator())
        }

        menu.addItem(ActionItem("Open URLy Bird") { model.showMain() })
        let palette = ActionItem("Open Palette") { model.showPalette() }
        if let hotkey = model.activeHotkey {
            palette.keyEquivalent = hotkey.key.lowercased()
            palette.keyEquivalentModifierMask = Self.mask(hotkey.modifiers)
        }
        menu.addItem(palette)
        menu.addItem(ActionItem("Open Link from Clipboard...") { model.openClipboardLink() })
        menu.addItem(ActionItem("Clean Link on Clipboard") { model.cleanClipboardLink() })

        let recent = model.historyStore.history.recent(10)
        if !recent.isEmpty {
            menu.addItem(.separator())
            menu.addItem(.sectionHeader(title: "Recent"))
            for entry in recent {
                let row = NSMenuItem(title: LinkFormat.title(entry.refined), action: nil, keyEquivalent: "")
                row.image = model.icon(forApp: entry.sourceApp).map(Self.small)
                let sub = NSMenu()
                sub.addItem(ActionItem("Open in...") { model.reopen(entry) })
                sub.addItem(ActionItem("Copy Link") { LinkFormat.copy(entry.refined) })
                if entry.original != entry.refined {
                    sub.addItem(ActionItem("Copy Original Link") { LinkFormat.copy(entry.original) })
                }
                row.submenu = sub
                menu.addItem(row)
            }
        }

        menu.addItem(.separator())
        let settings = ActionItem("Settings...") { model.showSettings() }
        settings.keyEquivalent = ","
        menu.addItem(settings)
        menu.addItem(ActionItem("Rescan Browsers") { model.rescan() })
        menu.addItem(ActionItem("Check for Updates...") { model.updater.checkForUpdates() })
        menu.addItem(ActionItem("Report a Bug...") { model.reportBug() })
        menu.addItem(.separator())
        let quit = ActionItem("Quit URLy Bird") { NSApp.terminate(nil) }
        quit.keyEquivalent = "q"
        menu.addItem(quit)
    }

    private static func small(_ image: NSImage) -> NSImage {
        let copy = image.copy() as! NSImage
        copy.size = NSSize(width: 16, height: 16)
        return copy
    }

    private static func mask(_ modifiers: [Modifier]) -> NSEvent.ModifierFlags {
        modifiers.reduce(into: NSEvent.ModifierFlags()) { flags, m in
            switch m {
            case .command: flags.insert(.command)
            case .option: flags.insert(.option)
            case .control: flags.insert(.control)
            case .shift: flags.insert(.shift)
            }
        }
    }
}

/// A menu item that runs a closure.
@MainActor
private final class ActionItem: NSMenuItem {
    private let handler: @MainActor () -> Void

    init(_ title: String, handler: @escaping @MainActor () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func run() { handler() }
}

private extension NSMenuItem {
    static func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }
}

/// How links are shown and copied in menus and lists.
enum LinkFormat {
    static func title(_ url: URL) -> String {
        if url.isFileURL { return url.lastPathComponent }
        var s = (url.host ?? "") + url.path
        if s.hasPrefix("www.") { s.removeFirst(4) }
        return s.count > 50 ? String(s.prefix(49)) + "..." : s
    }

    static func copy(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
    }
}
