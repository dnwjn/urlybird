import Foundation

/// A routing rule. All conditions that are set must match; first matching rule wins.
public struct Rule: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String?
    public var enabled: Bool
    /// Bundle ids of the apps the link may come from.
    public var sourceApps: [String]?
    public var matcher: URLMatcher?
    public var time: TimeCondition?
    /// `Target.id` of the target to open, always in canonical form (sorted
    /// keys, standard percent-encoding) so it compares equal to discovered
    /// targets even when written by hand. An id that doesn't parse is kept.
    public var target: String {
        didSet { if target != oldValue { target = Self.canonical(target) } }
    }

    static func canonical(_ id: String) -> String { Target(id: id)?.id ?? id }

    public init(
        id: UUID = UUID(),
        name: String? = nil,
        enabled: Bool = true,
        sourceApps: [String]? = nil,
        matcher: URLMatcher? = nil,
        time: TimeCondition? = nil,
        target: String
    ) {
        self.id = id
        self.name = name
        self.enabled = enabled
        self.sourceApps = sourceApps
        self.matcher = matcher
        self.time = time
        self.target = Self.canonical(target)
    }

    enum CodingKeys: String, CodingKey { case id, name, enabled, sourceApps, matcher, time, target }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        sourceApps = try c.decodeIfPresent([String].self, forKey: .sourceApps)
        matcher = try c.decodeIfPresent(URLMatcher.self, forKey: .matcher)
        time = try c.decodeIfPresent(TimeCondition.self, forKey: .time)
        target = Self.canonical(try c.decode(String.self, forKey: .target))
    }
}

/// How a rule matches the (refined) URL. JSON: `{"type":"domain","value":"github.com"}`.
public enum URLMatcher: Equatable, Sendable {
    /// Host equals the value (case-insensitive).
    case host(String)
    /// Host equals the value or is a subdomain of it.
    case domain(String)
    /// The URL string starts with the value.
    case prefix(String)
    /// The URL string matches the regular expression.
    case regex(String)
}

extension URLMatcher: Codable {
    enum CodingKeys: String, CodingKey { case type, value }
    enum Kind: String, Codable { case host, domain, prefix, regex }

    public var kind: String {
        switch self {
        case .host: "host"
        case .domain: "domain"
        case .prefix: "prefix"
        case .regex: "regex"
        }
    }

    public var value: String {
        switch self {
        case .host(let v), .domain(let v), .prefix(let v), .regex(let v): v
        }
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let value = try c.decode(String.self, forKey: .value)
        switch try c.decode(Kind.self, forKey: .type) {
        case .host: self = .host(value)
        case .domain: self = .domain(value)
        case .prefix: self = .prefix(value)
        case .regex: self = .regex(value)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(kind, forKey: .type)
        try c.encode(value, forKey: .value)
    }
}

/// A local time of day. JSON: `"HH:mm"`.
public struct ClockTime: Comparable, Hashable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    public var minutes: Int { hour * 60 + minute }

    public static func < (lhs: ClockTime, rhs: ClockTime) -> Bool { lhs.minutes < rhs.minutes }

    public init?(string: String) {
        let parts = string.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]),
              (0...23).contains(h), (0...59).contains(m) else { return nil }
        self.init(hour: h, minute: m)
    }

    public var string: String { String(format: "%02d:%02d", hour, minute) }
}

extension ClockTime: Codable {
    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        let s = try c.decode(String.self)
        guard let t = ClockTime(string: s) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid time \(s), expected HH:mm")
        }
        self = t
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(string)
    }
}

/// Days (ISO weekday: 1 = Monday ... 7 = Sunday) and a time window.
/// `from > to` crosses midnight; `from == to` means the whole day.
public struct TimeCondition: Codable, Equatable, Sendable {
    public var days: Set<Int>
    public var from: ClockTime
    public var to: ClockTime

    public init(days: Set<Int>, from: ClockTime, to: ClockTime) {
        self.days = days
        self.from = from
        self.to = to
    }

    enum CodingKeys: String, CodingKey { case days, from, to }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        days = try c.decodeIfPresent(Set<Int>.self, forKey: .days) ?? Set(1...7)
        from = try c.decodeIfPresent(ClockTime.self, forKey: .from) ?? ClockTime(hour: 0, minute: 0)
        to = try c.decodeIfPresent(ClockTime.self, forKey: .to) ?? ClockTime(hour: 0, minute: 0)
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(days.sorted(), forKey: .days)
        try c.encode(from, forKey: .from)
        try c.encode(to, forKey: .to)
    }
}
