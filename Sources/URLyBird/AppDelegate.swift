import AppKit
import os
import URLyBirdCore
import URLyBirdPlatform

extension String {
    init(fourCharCode code: UInt32) {
        self = String(decoding: [24, 16, 8, 0].map { UInt8((code >> $0) & 0xFF) }, as: UTF8.self)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private let logger = Logger(subsystem: "dev.urlybird.URLyBird", category: "app")

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Before launch finishes, so a link that launched the app is caught.
        model.installIntake()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Started by the user (not by a link, a file or login): show the window.
        let event = NSAppleEventManager.shared().currentAppleEvent
        let showWindow = LaunchReason.showsWindow(for: event, linkArrived: model.receivedLink)
        logger.notice("launched by event \(event.map { String(fourCharCode: $0.eventID) } ?? "none", privacy: .public) link=\(self.model.receivedLink) window=\(showWindow)")
        model.start()
        if showWindow { model.showMain() }
    }

    /// Opening the app again (Finder, Spotlight, Dock) shows the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        model.showMain()
        return false
    }

    /// HTML files and file URLs opened with the default browser.
    func application(_ application: NSApplication, open urls: [URL]) {
        let front = NSWorkspace.shared.frontmostApplication
        let sender = front == NSRunningApplication.current ? nil : front?.bundleIdentifier
        for url in urls {
            model.handle(LinkRequest(url: url, sourceApp: sender, date: Date(), mode: .click, forcePicker: NSEvent.modifierFlags.contains(.option)))
        }
    }
}
