import Foundation

/// Reads profiles from a Chromium `Local State` file (`profile.info_cache`).
public enum ChromiumLocalState {
    public static func profiles(_ data: Data) -> [(dir: String, name: String)] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let profile = root["profile"] as? [String: Any],
              let cache = profile["info_cache"] as? [String: Any] else { return [] }
        let profiles = cache.compactMap { dir, value -> (dir: String, name: String)? in
            guard let info = value as? [String: Any], let name = info["name"] as? String else { return nil }
            return (dir, name)
        }
        return profiles.sorted { a, b in
            if a.dir == "Default" { return b.dir != "Default" }
            if b.dir == "Default" { return false }
            return a.dir.localizedStandardCompare(b.dir) == .orderedAscending
        }
    }
}
