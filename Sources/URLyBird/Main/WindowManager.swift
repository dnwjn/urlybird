import AppKit
import os
import SwiftUI

/// Owns the main and settings windows. URLy Bird is a menu-bar agent; while
/// one of its windows is open it becomes a regular app (Dock icon, ⌘-Tab,
/// app menu), and goes back to the background when they close.
@MainActor
final class WindowManager: NSObject, NSWindowDelegate {
    private weak var model: AppModel?
    private var main: NSWindow?
    private var settings: NSWindow?

    init(model: AppModel) {
        self.model = model
    }

    func showMain() {
        guard let model else { return }
        let window = main ?? makeWindow(
            title: "URLy Bird",
            content: MainView(model: model),
            size: NSSize(width: 560, height: 620),
            resizable: true,
            autosave: "URLyBirdMain"
        )
        main = window
        present(window)
    }

    func showSettings() {
        guard let model else { return }
        let window = settings ?? makeWindow(
            title: "URLy Bird Settings",
            content: SettingsView(model: model),
            size: NSSize(width: 620, height: 520),
            resizable: false,
            autosave: "URLyBirdSettings"
        )
        settings = window
        present(window)
    }

    private func makeWindow(title: String, content: some View, size: NSSize, resizable: Bool, autosave: String) -> NSWindow {
        var style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable]
        if resizable { style.insert(.resizable) }
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: style, backing: .buffered, defer: false)
        window.title = title
        let controller = NSHostingController(rootView: content)
        controller.sizingOptions = [.minSize] // the window can be larger than the content's minimum
        window.contentViewController = controller
        window.setContentSize(size)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.setFrameAutosaveName(autosave)
        return window
    }

    private func present(_ window: NSWindow) {
        let wasAccessory = NSApp.activationPolicy() != .regular
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        // The policy change takes effect on the next run-loop turn; activate after it.
        DispatchQueue.main.async {
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
            Self.logger.notice("window \(window.title, privacy: .public) shown active=\(NSApp.isActive) wasAccessory=\(wasAccessory)")
        }
    }

    private static let logger = Logger(subsystem: "dev.urlybird.URLyBird", category: "app")

    func windowWillClose(_ notification: Notification) {
        let closing = notification.object as? NSWindow
        let stillOpen = [main, settings].contains { $0 !== closing && $0?.isVisible == true }
        if !stillOpen { NSApp.setActivationPolicy(.accessory) }
    }
}
