import Foundation

/// Rules in plain language, for the Rules list and the rule editor.
public enum RuleDescription {
    public static let weekdays: Set<Int> = [1, 2, 3, 4, 5]
    public static let weekend: Set<Int> = [6, 7]
    public static let everyDay: Set<Int> = Set(1...7)
    /// ISO order: Monday first.
    public static let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    public static func days(_ days: Set<Int>) -> String {
        switch days {
        case everyDay: "every day"
        case weekdays: "weekdays"
        case weekend: "weekend"
        case []: "no days"
        default: days.sorted().filter { (1...7).contains($0) }.map { dayNames[$0 - 1] }.joined(separator: ", ")
        }
    }

    /// "9:00-17:00", or "" for the whole day.
    public static func timeRange(_ t: TimeCondition) -> String {
        t.from == t.to ? "" : "\(t.from.hour):\(String(format: "%02d", t.from.minute))-\(t.to.hour):\(String(format: "%02d", t.to.minute))"
    }

    /// "9-17" or "9:30-17", or "" for the whole day.
    public static func compactTimeRange(_ t: TimeCondition) -> String {
        t.from == t.to ? "" : "\(compact(t.from))-\(compact(t.to))"
    }

    private static func compact(_ c: ClockTime) -> String {
        c.minute == 0 ? "\(c.hour)" : "\(c.hour):\(String(format: "%02d", c.minute))"
    }

    /// Spells out the two cases the times alone don't make clear.
    public static func timeHint(_ t: TimeCondition) -> String? {
        if t.from == t.to { return "all day" }
        if t.to < t.from { return "until \(t.to.string) the next day" }
        return nil
    }

    public static func link(_ m: URLMatcher?) -> String {
        switch m {
        case nil: "any link"
        case .domain(let v): v
        case .host(let v): "only \(v)"
        case .prefix(let v): "starts with \(v)"
        case .regex(let v): "matches \(v)"
        }
    }

    /// "github.com → Zen · Work"
    public static func summary(_ rule: Rule, targetLabel: (String) -> String) -> String {
        (rule.matcher == nil ? "Any link" : link(rule.matcher)) + " → " + targetLabel(rule.target)
    }

    /// The extra conditions as short badges: "from Slack", "weekdays 9-17".
    public static func badges(_ rule: Rule, appName: (String) -> String) -> [String] {
        var badges: [String] = []
        if let apps = from(rule, appName: appName) { badges.append(apps) }
        if let t = rule.time { badges.append(join(days(t.days), compactTimeRange(t))) }
        return badges
    }

    /// The extra conditions in one line: "from Slack · weekdays 9:00-17:00".
    public static func conditions(_ rule: Rule, appName: (String) -> String) -> String {
        var parts: [String] = []
        if let apps = from(rule, appName: appName) { parts.append(apps) }
        if let t = rule.time { parts.append(join(days(t.days), timeRange(t))) }
        return parts.joined(separator: " · ")
    }

    private static func from(_ rule: Rule, appName: (String) -> String) -> String? {
        guard let apps = rule.sourceApps, !apps.isEmpty else { return nil }
        return "from " + apps.map(appName).joined(separator: ", ")
    }

    private static func join(_ a: String, _ b: String) -> String { b.isEmpty ? a : "\(a) \(b)" }

    /// Example hosts and whether a domain or host matcher takes them, worked
    /// out with the real matcher. Empty for other kinds.
    public static func examples(_ m: URLMatcher?) -> [(host: String, matches: Bool)] {
        let hosts: [String]
        switch m {
        case .domain(let v) where !URLMatcher.hostValue(v).isEmpty:
            let d = URLMatcher.hostValue(v)
            hosts = [d, "docs." + d, "not" + d]
        case .host(let v) where !URLMatcher.hostValue(v).isEmpty:
            let d = URLMatcher.hostValue(v)
            hosts = [d, "docs." + d]
        default:
            return []
        }
        return hosts.compactMap { host in
            URL(string: "https://\(host)/").map { (host, m!.matches($0)) }
        }
    }
}
