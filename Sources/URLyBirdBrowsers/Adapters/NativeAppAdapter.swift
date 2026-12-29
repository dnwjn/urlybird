import Foundation
import URLyBirdCore

/// A desktop app that should get certain links instead of a browser.
public struct NativeAppPreset: Sendable {
    public var bundleId: String
    public var name: String
    /// Domains suggested as rules when the app is installed.
    public var domains: [String]
    /// Turns a web link into the app's own URL; nil opens the link as-is.
    public var transform: @Sendable (URL) -> URL?
}

/// Native app targets (Zoom, Teams, Spotify, ...). Add an app with a row in `presets`.
public struct NativeAppAdapter: BrowserAdapter {
    public let id = "app"

    public init() {}

    public static let presets: [NativeAppPreset] = [
        NativeAppPreset(bundleId: "us.zoom.xos", name: "Zoom", domains: ["zoom.us"], transform: zoom),
        NativeAppPreset(bundleId: "com.microsoft.teams2", name: "Microsoft Teams", domains: ["teams.microsoft.com"], transform: teams),
        NativeAppPreset(bundleId: "com.spotify.client", name: "Spotify", domains: ["open.spotify.com"], transform: spotify),
        NativeAppPreset(bundleId: "com.figma.Desktop", name: "Figma", domains: ["figma.com"], transform: { _ in nil }),
        NativeAppPreset(bundleId: "com.linear", name: "Linear", domains: ["linear.app"], transform: { _ in nil }),
        // Public notion.site pages aren't suggested: the app only opens workspace pages.
        NativeAppPreset(bundleId: "notion.id", name: "Notion", domains: ["notion.so"], transform: notion),
    ]

    public static var bundleIds: [String] { presets.map(\.bundleId) }

    public func handles(_ app: InstalledApp) -> Bool { Self.preset(app.bundleId) != nil }

    public func discoverTargets(for app: InstalledApp, files: any FileReader) -> [DiscoveredTarget] {
        [DiscoveredTarget(target: Target(app: app.bundleId), label: Self.preset(app.bundleId)?.name ?? app.name)]
    }

    public func launchCommand(for url: URL, target: Target, app: InstalledApp, files: any FileReader) -> LaunchCommand? {
        let converted = Self.preset(app.bundleId)?.transform(url) ?? url
        return .open(url: converted, app: app.bundleURL)
    }

    /// One "<App> links" rule per domain of each installed preset.
    public static func suggestedRules(installed: [InstalledApp]) -> [Rule] {
        let ids = Set(installed.map(\.bundleId))
        return presets.filter { ids.contains($0.bundleId) }.flatMap { preset in
            preset.domains.map { Rule(name: "\(preset.name) links", matcher: .domain($0), target: Target(app: preset.bundleId).id) }
        }
    }

    static func preset(_ bundleId: String) -> NativeAppPreset? {
        presets.first { $0.bundleId == bundleId }
    }

    // MARK: Transforms

    static func zoom(_ url: URL) -> URL? {
        guard let host = url.host, let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        guard parts.count >= 2, parts[0] == "j", parts[1].allSatisfy(\.isNumber) else { return nil }
        var out = URLComponents()
        out.scheme = "zoommtg"
        out.host = host
        out.path = "/join"
        var items = [URLQueryItem(name: "action", value: "join"), URLQueryItem(name: "confno", value: parts[1])]
        if let pwd = c.queryItems?.first(where: { $0.name == "pwd" })?.value { items.append(URLQueryItem(name: "pwd", value: pwd)) }
        out.queryItems = items
        return out.url
    }

    static func teams(_ url: URL) -> URL? {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false), !c.percentEncodedPath.isEmpty else { return nil }
        let query = c.percentEncodedQuery.map { "?\($0)" } ?? ""
        return URL(string: "msteams:\(c.percentEncodedPath)\(query)")
    }

    /// `https://www.notion.so/<path>` → `notion://www.notion.so/<path>`: the app
    /// registers only `notion://`, the same form its own "Open in app" uses.
    static func notion(_ url: URL) -> URL? {
        guard let host = url.host?.lowercased(), host == "notion.so" || host.hasSuffix(".notion.so"),
              var c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        c.scheme = "notion"
        c.host = "www.notion.so"
        c.port = nil
        return c.url
    }

    static let spotifyTypes: Set<String> = ["track", "album", "playlist", "artist", "episode", "show"]

    static func spotify(_ url: URL) -> URL? {
        var parts = url.pathComponents.filter { $0 != "/" }
        if parts.first?.hasPrefix("intl-") == true { parts.removeFirst() }
        guard parts.count >= 2, spotifyTypes.contains(parts[0]) else { return nil }
        return URL(string: "spotify:\(parts[0]):\(parts[1])")
    }
}
