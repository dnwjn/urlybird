import Foundation
import URLyBirdCore

/// Zen: a Firefox fork with spaces. A space is targeted through its default
/// container: the app opens `ext+container:name=...&url=...` (handled by the
/// "Open external links in a container" add-on) and Zen, with
/// `zen.workspaces.force-container-workspace` on, switches to that space.
public struct ZenAdapter: BrowserAdapter {
    public let id = "zen"
    static let member = BrowserFamilyMember(bundleId: "app.zen-browser.zen", supportPath: "zen")

    public init() {}

    public func handles(_ app: InstalledApp) -> Bool { app.bundleId == Self.member.bundleId }

    public func discoverTargets(for app: InstalledApp, files: any FileReader) -> [DiscoveredTarget] {
        let gecko = GeckoAdapter(members: [Self.member])
        let profiles = gecko.profiles(supportPath: Self.member.supportPath, files: files, appPath: app.bundleURL.path)
        guard !profiles.isEmpty else { return [DiscoveredTarget(target: Target(app: app.bundleId), label: app.name)] }

        return profiles.flatMap { profile -> [DiscoveredTarget] in
            // The profile is always named (see GeckoAdapter); only the label leaves the default out.
            let base = ["profile": profile.name]
            let prefix = profile.isDefault ? app.name : "\(app.name) · \(profile.name)"
            let found = { (params: [String: String], label: String) in
                DiscoveredTarget(target: Target(app: app.bundleId, params: params), label: label, isDefaultProfile: profile.isDefault)
            }
            var targets = [found(base, prefix)]

            let containers = files.read(profile.path.appending(path: "containers.json")).map(Containers.parse) ?? []
            let spaces = files.read(profile.path.appending(path: "zen-sessions.jsonlz4"))
                .flatMap(MozLZ4.decode).map(ZenSessions.spaces) ?? []

            var usedContainers = Set<Int>()
            for space in spaces where space.containerId > 0 {
                guard let container = containers.first(where: { $0.id == space.containerId }) else { continue }
                usedContainers.insert(container.id)
                var params = base
                params["container"] = container.name
                params["space"] = space.name
                targets.append(found(params, "\(prefix) · \(space.name)"))
            }
            for container in containers where !usedContainers.contains(container.id) {
                var params = base
                params["container"] = container.name
                targets.append(found(params, "\(prefix) · \(container.name) (container)"))
            }
            return targets
        }
    }

    public func launchCommand(for url: URL, target: Target, app: InstalledApp, files: any FileReader) -> LaunchCommand? {
        let profile = GeckoAdapter(members: [Self.member]).launchProfile(target, app: app, files: files)
        guard let container = target.params["container"] else {
            return GeckoAdapter.launch(url.absoluteString, fallbackURL: url, profile: profile, app: app)
        }
        let ext = Self.containerURL(container: container, url: url)
        return GeckoAdapter.launch(ext.absoluteString, fallbackURL: ext, profile: profile, app: app)
    }

    /// Only unreserved ASCII stays literal, so `&`, `#`, `=` and non-ASCII
    /// in the original URL survive the round trip.
    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    public static func containerURL(container: String, url: URL) -> URL {
        let name = container.addingPercentEncoding(withAllowedCharacters: unreserved) ?? container
        let link = url.absoluteString.addingPercentEncoding(withAllowedCharacters: unreserved) ?? url.absoluteString
        return URL(string: "ext+container:name=\(name)&url=\(link)")!
    }
}
