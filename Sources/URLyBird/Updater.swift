import AppKit
import Sparkle
import URLyBirdCore

/// Sparkle behind the app's two update controls: "Check for Updates..." and
/// the "Check for updates automatically" setting. Info.plist turns automatic
/// checks and silent installs off and silences Sparkle's "check
/// automatically?" prompt, so URLy Bird stays offline until the user asks.
@MainActor
final class Updater {
    /// Nil in a build without the release signing key (local builds before
    /// it was set up): Sparkle would refuse to start and alert at every launch.
    private let controller: SPUStandardUpdaterController?

    init() {
        controller = UpdateFeed.isConfigured(info: Bundle.main.infoDictionary ?? [:])
            ? SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
            : nil
    }

    /// Shows Sparkle's window: up to date, an error, or the new version's
    /// notes with Install Update.
    func checkForUpdates() {
        // A menu bar app isn't active, and the window would open behind others.
        NSApp.activate()
        guard let controller else {
            let alert = NSAlert()
            alert.messageText = "Updates aren't set up in this build"
            alert.informativeText = "It has no update signing key. Download URLy Bird from GitHub Releases to get updates."
            alert.runModal()
            return
        }
        controller.checkForUpdates(nil)
    }

    /// Stored by Sparkle in the app's user defaults.
    var automaticallyChecks: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set { controller?.updater.automaticallyChecksForUpdates = newValue }
    }
}
