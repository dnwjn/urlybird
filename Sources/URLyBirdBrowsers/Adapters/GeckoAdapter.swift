import Foundation
import URLyBirdCore

/// A Firefox-family profile from `profiles.ini`.
public struct GeckoProfile: Equatable, Sendable {
    public var name: String
    public var path: URL
    public var isDefault: Bool
}

/// Firefox and its forks: profiles from `profiles.ini`, launched with `-P`.
/// The default profile gets no `profile` param, so targets match across Macs.
/// Add a fork by adding a row to `members`.
public struct GeckoAdapter: BrowserAdapter {
    public let id = "gecko"

    public static let members: [BrowserFamilyMember] = [
        BrowserFamilyMember(bundleId: "org.mozilla.firefox", supportPath: "Firefox"),
        BrowserFamilyMember(bundleId: "org.mozilla.firefoxdeveloperedition", supportPath: "Firefox"),
        BrowserFamilyMember(bundleId: "org.mozilla.nightly", supportPath: "Firefox"),
        BrowserFamilyMember(bundleId: "org.mozilla.librewolf", supportPath: "librewolf"),
        BrowserFamilyMember(bundleId: "one.ablaze.floorp", supportPath: "Floorp"),
        BrowserFamilyMember(bundleId: "net.waterfox.waterfox", supportPath: "Waterfox"),
    ]

    let members: [BrowserFamilyMember]

    public init(members: [BrowserFamilyMember] = GeckoAdapter.members) {
        self.members = members
    }

    public func handles(_ app: InstalledApp) -> Bool { members.contains { $0.bundleId == app.bundleId } }

    public func discoverTargets(for app: InstalledApp, files: any FileReader) -> [DiscoveredTarget] {
        guard let member = members.first(where: { $0.bundleId == app.bundleId }) else { return [] }
        let profiles = profiles(supportPath: member.supportPath, files: files)
        guard !profiles.isEmpty else { return [DiscoveredTarget(target: Target(app: app.bundleId), label: app.name)] }
        return profiles.map { profile in
            profile.isDefault
                ? DiscoveredTarget(target: Target(app: app.bundleId), label: app.name)
                : DiscoveredTarget(target: Target(app: app.bundleId, params: ["profile": profile.name]), label: "\(app.name) · \(profile.name)")
        }
    }

    public func launchCommand(for url: URL, target: Target, app: InstalledApp, files: any FileReader) -> LaunchCommand? {
        Self.launch(url.absoluteString, fallbackURL: url, profile: target.params["profile"], app: app)
    }

    /// Opens `argument` (a URL string) in `app`, in `profile` if given.
    static func launch(_ argument: String, fallbackURL: URL, profile: String?, app: InstalledApp) -> LaunchCommand? {
        guard let profile else { return .open(url: fallbackURL, app: app.bundleURL) }
        return .launch(app: app.bundleURL, args: ["-P", profile, argument])
    }

    /// Profiles in `<supportPath>/profiles.ini`, default first, then file order.
    public func profiles(supportPath: String, files: any FileReader) -> [GeckoProfile] {
        let base = files.appSupport(supportPath)
        guard let data = files.read(base.appending(path: "profiles.ini")) else { return [] }
        let sections = INI.parse(String(decoding: data, as: UTF8.self))
        let installDefault = sections.first { $0.section.hasPrefix("Install") }?.values["Default"]
        let raw = sections.filter { $0.section.hasPrefix("Profile") }.compactMap { s -> (name: String, path: String, flag: Bool, relative: Bool)? in
            guard let name = s.values["Name"], let path = s.values["Path"] else { return nil }
            return (name, path, s.values["Default"] == "1", s.values["IsRelative"] != "0")
        }
        let defaultPath = installDefault.flatMap { d in raw.first { $0.path == d }?.path }
            ?? raw.first { $0.flag }?.path
            ?? raw.first?.path
        let profiles = raw.map { p in
            GeckoProfile(
                name: p.name,
                path: p.relative ? base.appending(path: p.path) : URL(fileURLWithPath: p.path),
                isDefault: p.path == defaultPath
            )
        }
        return profiles.filter(\.isDefault) + profiles.filter { !$0.isDefault }
    }
}
