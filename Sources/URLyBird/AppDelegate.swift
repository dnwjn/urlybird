import AppKit
import URLyBirdCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Before launch finishes, so a link that launched the app is caught.
        model.installIntake()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.start()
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
