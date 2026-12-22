import Foundation
import URLyBirdCore

/// Picks the adapter for each app: the first adapter that handles it wins,
/// and `GenericAdapter` (last) handles everything else.
public struct BrowserRegistry: Sendable {
    public let adapters: [any BrowserAdapter]

    public init(adapters: [any BrowserAdapter] = BrowserRegistry.defaultAdapters) {
        self.adapters = adapters
    }

    public static var defaultAdapters: [any BrowserAdapter] {
        [ZenAdapter(), GeckoAdapter(), ChromiumAdapter(), SafariAdapter(), NativeAppAdapter(), GenericAdapter()]
    }

    public func adapter(for app: InstalledApp) -> any BrowserAdapter {
        adapters.first { $0.handles(app) } ?? GenericAdapter()
    }

    public func discover(apps: [InstalledApp], files: any FileReader) -> [DiscoveredTarget] {
        apps.flatMap { adapter(for: $0).discoverTargets(for: $0, files: files) }
    }

    /// Nil when the target's app isn't installed or the adapter can't resolve it.
    public func launchCommand(for url: URL, target: Target, apps: [InstalledApp], files: any FileReader) -> LaunchCommand? {
        guard let app = apps.first(where: { $0.bundleId == target.app }) else { return nil }
        return adapter(for: app).launchCommand(for: url, target: target, app: app, files: files)
    }
}
