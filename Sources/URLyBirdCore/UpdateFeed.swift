import Foundation

public enum UpdateFeed {
    /// Whether this build can check for updates: Sparkle needs the release
    /// signing key's public half (32 bytes, base64) in `SUPublicEDKey`, and
    /// without it shows a "failed to start" alert at every launch.
    public static func isConfigured(info: [String: Any]) -> Bool {
        guard let key = info["SUPublicEDKey"] as? String, let data = Data(base64Encoded: key) else { return false }
        return data.count == 32
    }
}
