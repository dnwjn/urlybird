import Foundation

/// One browser in a family that shares a profile format.
public struct BrowserFamilyMember: Sendable {
    public var bundleId: String
    /// Data folder, relative to `~/Library/Application Support`.
    public var supportPath: String

    public init(bundleId: String, supportPath: String) {
        self.bundleId = bundleId
        self.supportPath = supportPath
    }
}
