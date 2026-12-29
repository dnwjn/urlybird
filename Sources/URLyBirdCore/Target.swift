import Foundation

/// Where a link can be opened: an app (by bundle id) plus adapter-specific
/// parameters such as `profile`, `container` or `space`.
///
/// The identity deliberately excludes which adapter handles the app, so moving
/// an app to a new adapter later keeps existing configs working. In JSON a
/// target is its string `id`: `<bundleId>` or `<bundleId>?k=v&k=v` (keys sorted).
public struct Target: Hashable, Sendable {
    public var app: String
    public var params: [String: String]

    public init(app: String, params: [String: String] = [:]) {
        self.app = app
        self.params = params
    }

    public var id: String {
        guard !params.isEmpty else { return app }
        let query = params.keys.sorted()
            .map { "\(Self.encode($0))=\(Self.encode(params[$0]!))" }
            .joined(separator: "&")
        return "\(app)?\(query)"
    }

    public init?(id: String) {
        let parts = id.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        guard let appPart = parts.first, !appPart.isEmpty else { return nil }
        var params: [String: String] = [:]
        if parts.count == 2, !parts[1].isEmpty {
            for pair in parts[1].split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                guard kv.count == 2,
                      let key = String(kv[0]).removingPercentEncoding,
                      let value = String(kv[1]).removingPercentEncoding
                else { return nil }
                params[key] = value
            }
        }
        self.init(app: String(appPart), params: params)
    }

    private static let allowed: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "&=?+")
        return set
    }()

    private static func encode(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }
}

extension Target: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let id = try container.decode(String.self)
        guard let target = Target(id: id) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid target id: \(id)")
        }
        self = target
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(id)
    }
}

/// A target as the user configured it: order, label, visibility, shortcut.
public struct TargetEntry: Codable, Equatable, Sendable {
    public var target: Target
    public var label: String?
    public var hidden: Bool
    public var hotkey: String?

    public init(target: Target, label: String? = nil, hidden: Bool = false, hotkey: String? = nil) {
        self.target = target
        self.label = label
        self.hidden = hidden
        self.hotkey = hotkey
    }

    enum CodingKeys: String, CodingKey { case target, label, hidden, hotkey }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        target = try c.decode(Target.self, forKey: .target)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        hidden = try c.decodeIfPresent(Bool.self, forKey: .hidden) ?? false
        hotkey = try c.decodeIfPresent(String.self, forKey: .hotkey)
    }
}

/// A target found on this Mac by a browser adapter, with its default label.
public struct DiscoveredTarget: Hashable, Sendable {
    public var target: Target
    public var label: String
    /// Belongs to the browser's current default profile (Firefox family and
    /// Zen). A config target whose profile isn't on this Mac falls back to it.
    public var isDefaultProfile: Bool

    public init(target: Target, label: String, isDefaultProfile: Bool = false) {
        self.target = target
        self.label = label
        self.isDefaultProfile = isDefaultProfile
    }
}
