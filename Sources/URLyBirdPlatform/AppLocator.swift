import AppKit
import URLyBirdBrowsers

/// Finds installed apps that can receive links.
public enum AppLocator {
    static let ownBundleIds: Set<String> = ["dev.urlybird.URLyBird", Bundle.main.bundleIdentifier ?? ""]

    /// Every app that can open https links, except URLy Bird itself.
    public static func browsers() -> [InstalledApp] {
        NSWorkspace.shared.urlsForApplications(toOpen: URL(string: "https://example.com")!)
            .compactMap(installedApp(at:))
            .filter { !ownBundleIds.contains($0.bundleId) }
    }

    public static func apps(bundleIds: [String]) -> [InstalledApp] {
        bundleIds.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.compactMap(installedApp(at:))
    }

    /// Browsers plus the given extra apps (e.g. native-app presets), de-duplicated.
    public static func all(extraBundleIds: [String]) -> [InstalledApp] {
        var seen = Set<String>()
        return (browsers() + apps(bundleIds: extraBundleIds)).filter { seen.insert($0.bundleId).inserted }
    }

    public static func installedApp(at url: URL) -> InstalledApp? {
        guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { return nil }
        var name = FileManager.default.displayName(atPath: url.path)
        if name.hasSuffix(".app") { name.removeLast(4) }
        return InstalledApp(bundleId: id, name: name, bundleURL: url, executableURL: bundle.executableURL)
    }
}
