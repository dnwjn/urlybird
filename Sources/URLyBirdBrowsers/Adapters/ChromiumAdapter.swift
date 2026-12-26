import Foundation
import URLyBirdCore

/// Chrome and its forks: profiles from `Local State`, launched with
/// `--profile-directory`. Add a fork by adding a row to `members`.
public struct ChromiumAdapter: BrowserAdapter {
    public let id = "chromium"

    public static let members: [BrowserFamilyMember] = [
        BrowserFamilyMember(bundleId: "com.google.Chrome", supportPath: "Google/Chrome"),
        BrowserFamilyMember(bundleId: "com.google.Chrome.beta", supportPath: "Google/Chrome Beta"),
        BrowserFamilyMember(bundleId: "com.brave.Browser", supportPath: "BraveSoftware/Brave-Browser"),
        BrowserFamilyMember(bundleId: "com.microsoft.edgemac", supportPath: "Microsoft Edge"),
        BrowserFamilyMember(bundleId: "com.vivaldi.Vivaldi", supportPath: "Vivaldi"),
        BrowserFamilyMember(bundleId: "org.chromium.Chromium", supportPath: "Chromium"),
        BrowserFamilyMember(bundleId: "net.imput.helium", supportPath: "net.imput.helium"),
    ]

    let members: [BrowserFamilyMember]

    public init(members: [BrowserFamilyMember] = ChromiumAdapter.members) {
        self.members = members
    }

    public func handles(_ app: InstalledApp) -> Bool { member(for: app) != nil }

    public func discoverTargets(for app: InstalledApp, files: any FileReader) -> [DiscoveredTarget] {
        let profiles = self.profiles(for: app, files: files)
        guard profiles.count > 1 else {
            return [DiscoveredTarget(target: Target(app: app.bundleId), label: app.name)]
        }
        // The plain target is always offered: it opens the last used profile, and a
        // rule made on a Mac with a single profile keeps working on this one.
        let plain = DiscoveredTarget(target: Target(app: app.bundleId), label: "\(app.name) (last used profile)")
        return [plain] + profiles.map {
            DiscoveredTarget(target: Target(app: app.bundleId, params: ["profile": $0.name]), label: "\(app.name) · \($0.name)")
        }
    }

    public func launchCommand(for url: URL, target: Target, app: InstalledApp, files: any FileReader) -> LaunchCommand? {
        guard let profile = target.params["profile"] else { return .open(url: url, app: app.bundleURL) }
        guard let dir = profiles(for: app, files: files).first(where: { $0.name == profile })?.dir else { return nil }
        return .launch(app: app.bundleURL, args: ["--profile-directory=\(dir)", url.absoluteString])
    }

    private func member(for app: InstalledApp) -> BrowserFamilyMember? {
        members.first { $0.bundleId == app.bundleId }
    }

    private func profiles(for app: InstalledApp, files: any FileReader) -> [(dir: String, name: String)] {
        guard let member = member(for: app),
              let data = files.read(files.appSupport(member.supportPath).appending(path: "Local State")) else { return [] }
        return ChromiumLocalState.profiles(data)
    }
}
