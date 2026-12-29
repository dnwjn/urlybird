/// The app's version as the build stamped it into Info.plist: the release
/// version from the tag (or `0.0.0-dev`) and the build number (commit count).
public struct AppVersion: Equatable, Sendable {
    public let short: String
    public let build: String

    public init(info: [String: Any]) {
        short = info["CFBundleShortVersionString"] as? String ?? "0.0.0-dev"
        build = info["CFBundleVersion"] as? String ?? "0"
    }

    /// "0.2.0 (57)", as shown in Settings and sent with bug reports.
    public var display: String { "\(short) (\(build))" }
}
