import AppKit
import URLyBirdBrowsers

/// Runs the launch commands that browser adapters describe. Everything goes
/// through LaunchServices, so browsers are never child processes of URLy Bird
/// (they keep their own environment and privacy permissions).
public enum LaunchExecutor {
    @MainActor
    public static func run(_ command: LaunchCommand) async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        switch command {
        case .launch(let app, let args):
            // A new instance reads the arguments and forwards them to the running one.
            configuration.arguments = args
            configuration.createsNewApplicationInstance = true
            _ = try await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
        case .open(let url, let app):
            _ = try await NSWorkspace.shared.open([url], withApplicationAt: app, configuration: configuration)
        }
    }
}
