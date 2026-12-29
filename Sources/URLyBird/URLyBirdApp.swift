import SwiftUI

@main
struct URLyBirdApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Windows and the menu bar item are AppKit-managed (WindowManager,
        // StatusItemController); this scene only supplies the app menu's
        // Settings command while a window is open.
        Settings { EmptyView() }
            .commands {
                CommandGroup(after: .appInfo) {
                    Button("Check for Updates...") { appDelegate.model.updater.checkForUpdates() }
                    Button("Report a Bug...") { appDelegate.model.reportBug() }
                }
                CommandGroup(replacing: .appSettings) {
                    Button("Settings...") { appDelegate.model.showSettings() }
                        .keyboardShortcut(",")
                }
            }
    }
}
