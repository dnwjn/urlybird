import Foundation
import URLyBirdCore

/// Safari. Profiles can't be targeted from outside yet; this adapter is where
/// that support would go.
public struct SafariAdapter: BrowserAdapter {
    public let id = "safari"
    static let bundleIds: Set<String> = ["com.apple.Safari", "com.apple.SafariTechnologyPreview"]

    public init() {}

    public func handles(_ app: InstalledApp) -> Bool { Self.bundleIds.contains(app.bundleId) }

    public func discoverTargets(for app: InstalledApp, files: any FileReader) -> [DiscoveredTarget] {
        [DiscoveredTarget(target: Target(app: app.bundleId), label: app.name)]
    }

    public func launchCommand(for url: URL, target: Target, app: InstalledApp, files: any FileReader) -> LaunchCommand? {
        .open(url: url, app: app.bundleURL)
    }
}
