import Foundation
import URLyBirdCore

/// Fallback for any app: one target, opened with macOS.
public struct GenericAdapter: BrowserAdapter {
    public let id = "generic"

    public init() {}

    public func handles(_ app: InstalledApp) -> Bool { true }

    public func discoverTargets(for app: InstalledApp, files: any FileReader) -> [DiscoveredTarget] {
        [DiscoveredTarget(target: Target(app: app.bundleId), label: app.name)]
    }

    public func launchCommand(for url: URL, target: Target, app: InstalledApp, files: any FileReader) -> LaunchCommand? {
        .open(url: url, app: app.bundleURL)
    }
}
