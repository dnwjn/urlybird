import Foundation
import URLyBirdCore

/// An installed app that can open links.
public struct InstalledApp: Hashable, Sendable {
    public var bundleId: String
    public var name: String
    public var bundleURL: URL
    public var executableURL: URL?

    public init(bundleId: String, name: String, bundleURL: URL, executableURL: URL?) {
        self.bundleId = bundleId
        self.name = name
        self.bundleURL = bundleURL
        self.executableURL = executableURL
    }
}

/// Read-only file access, injected so adapters stay pure and testable.
public protocol FileReader: Sendable {
    var home: URL { get }
    func read(_ url: URL) -> Data?
}

extension FileReader {
    /// `~/Library/Application Support/<relative>`.
    public func appSupport(_ relative: String) -> URL {
        home.appending(path: "Library/Application Support").appending(path: relative)
    }
}

/// How to open a link, described as a value. The platform layer runs it.
public enum LaunchCommand: Equatable, Sendable {
    /// Launch the app through LaunchServices with arguments (a new instance
    /// that hands off to a running one, like `open -na App --args ...`).
    case launch(app: URL, args: [String])
    /// Ask macOS to open the URL with the app.
    case open(url: URL, app: URL)
}

/// Knows one browser family: which apps it handles, which targets (profiles,
/// containers, spaces) they offer, and how to launch a link in one.
///
/// To support a new browser with its own model, add a type conforming to this
/// protocol and register it in `BrowserRegistry.defaultAdapters`. Forks of an
/// existing family only need a row in that adapter's `members` table.
public protocol BrowserAdapter: Sendable {
    var id: String { get }
    func handles(_ app: InstalledApp) -> Bool
    func discoverTargets(for app: InstalledApp, files: any FileReader) -> [DiscoveredTarget]
    func launchCommand(for url: URL, target: Target, app: InstalledApp, files: any FileReader) -> LaunchCommand?
}
