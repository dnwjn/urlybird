import Foundation
import URLyBirdCore

/// A Firefox-family profile from `profiles.ini`.
public struct GeckoProfile: Equatable, Sendable {
    public var name: String
    public var path: URL
    public var isDefault: Bool
}

/// Firefox and its forks: profiles from `profiles.ini`, launched with `-P`.
/// Every target names its profile, the default included, so a new default
/// profile doesn't re-point existing targets. The default profile keeps the
/// plain label ("Firefox") and opens without `-P`.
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
        let profiles = profiles(supportPath: member.supportPath, files: files, appPath: app.bundleURL.path)
        guard !profiles.isEmpty else { return [DiscoveredTarget(target: Target(app: app.bundleId), label: app.name)] }
        return profiles.map { profile in
            DiscoveredTarget(
                target: Target(app: app.bundleId, params: ["profile": profile.name]),
                label: profile.isDefault ? app.name : "\(app.name) · \(profile.name)",
                isDefaultProfile: profile.isDefault
            )
        }
    }

    public func launchCommand(for url: URL, target: Target, app: InstalledApp, files: any FileReader) -> LaunchCommand? {
        Self.launch(url.absoluteString, fallbackURL: url, profile: launchProfile(target, app: app, files: files), app: app)
    }

    /// The profile to pass with `-P`: nil for none or the current default, so
    /// the common case is a plain open that a running browser handles itself.
    func launchProfile(_ target: Target, app: InstalledApp, files: any FileReader) -> String? {
        guard let profile = target.params["profile"],
              let member = members.first(where: { $0.bundleId == app.bundleId }) else { return target.params["profile"] }
        let current = profiles(supportPath: member.supportPath, files: files, appPath: app.bundleURL.path).first(where: \.isDefault)
        return current?.name == profile ? nil : profile
    }

    /// Opens `argument` (a URL string) in `app`, in `profile` if given.
    static func launch(_ argument: String, fallbackURL: URL, profile: String?, app: InstalledApp) -> LaunchCommand? {
        guard let profile else { return .open(url: fallbackURL, app: app.bundleURL) }
        return .launch(app: app.bundleURL, args: ["-P", profile, argument])
    }

    /// Profiles in `<supportPath>/profiles.ini`, default first, then file order.
    ///
    /// Apps that share a folder (Firefox, Developer Edition, Nightly) each have
    /// an `[Install...]` section naming their default profile. The section that
    /// belongs to `appPath` is found through the default profile's
    /// `compatibility.ini`, which records the app that last ran it. Defaults of
    /// the other installs are left out, so they aren't listed under every app.
    /// Without that information the first `[Install...]` section is used.
    public func profiles(supportPath: String, files: any FileReader, appPath: String? = nil) -> [GeckoProfile] {
        let base = files.appSupport(supportPath)
        guard let data = files.read(base.appending(path: "profiles.ini")) else { return [] }
        let sections = INI.parse(String(decoding: data, as: UTF8.self))
        let raw = sections.filter { $0.section.hasPrefix("Profile") }.compactMap { s -> (name: String, path: String, flag: Bool, relative: Bool)? in
            guard let name = s.values["Name"], let path = s.values["Path"] else { return nil }
            return (name, path, s.values["Default"] == "1", s.values["IsRelative"] != "0")
        }
        let url = { (p: (name: String, path: String, flag: Bool, relative: Bool)) in
            p.relative ? base.appending(path: p.path) : URL(fileURLWithPath: p.path)
        }
        let installDefaults = sections.filter { $0.section.hasPrefix("Install") }.compactMap { $0.values["Default"] }
            .filter { d in raw.contains { $0.path == d } }

        // Which app last ran each install's default profile.
        let owner = { (path: String) -> String? in
            guard let p = raw.first(where: { $0.path == path }),
                  let ini = files.read(url(p).appending(path: "compatibility.ini")) else { return nil }
            return INI.parse(String(decoding: ini, as: UTF8.self)).first { $0.section == "Compatibility" }?.values["LastPlatformDir"]
        }
        let ours = { (dir: String?) -> Bool in
            guard let dir, let appPath else { return false }
            return dir == appPath || dir.hasPrefix(appPath + "/")
        }
        let mine = installDefaults.first { ours(owner($0)) }
        let others: Set<String> = mine == nil ? [] : Set(installDefaults.filter { $0 != mine && owner($0) != nil && !ours(owner($0)) })

        let defaultPath = mine
            ?? installDefaults.first
            ?? raw.first { $0.flag }?.path
            ?? raw.first?.path
        let profiles = raw.filter { !others.contains($0.path) }.map { p in
            GeckoProfile(name: p.name, path: url(p), isDefault: p.path == defaultPath)
        }
        return profiles.filter(\.isDefault) + profiles.filter { !$0.isDefault }
    }
}
