import Foundation

/// A Zen space and the container it opens tabs in (0 = none).
public struct ZenSpace: Equatable, Sendable {
    public var name: String
    public var containerId: Int

    public init(name: String, containerId: Int) {
        self.name = name
        self.containerId = containerId
    }
}

/// Reads spaces from Zen's decoded `zen-sessions.jsonlz4`.
public enum ZenSessions {
    public static func spaces(_ json: Data) -> [ZenSpace] {
        guard let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              let spaces = root["spaces"] as? [[String: Any]] else { return [] }
        let parsed = spaces.enumerated().compactMap { index, s -> (order: Int, index: Int, space: ZenSpace)? in
            guard let name = s["name"] as? String else { return nil }
            let container = s["containerTabId"] as? Int ?? 0
            return (s["position"] as? Int ?? Int.max, index, ZenSpace(name: name, containerId: container))
        }
        return parsed.sorted { ($0.order, $0.index) < ($1.order, $1.index) }.map(\.space)
    }
}
