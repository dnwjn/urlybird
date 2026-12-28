import Foundation

/// A rule as the rule editor edits it: plain fields for every control, the
/// `Rule` they build, and what's still wrong with them.
public struct RuleDraft: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable { case any, domain, host, prefix, regex }
    /// Where a problem is shown in the editor.
    public enum Field: Hashable, Sendable { case link, days, target, conditions }

    public var id: UUID
    /// Empty means no name.
    public var name: String
    public var enabled: Bool
    public var kind: Kind
    /// The link value as typed; normalised only when building the rule.
    public var value: String
    public var sourceApps: [String]
    public var useTime: Bool
    public var days: Set<Int>
    public var from: ClockTime
    public var to: ClockTime
    public var target: String
    /// The link part as loaded, so an untouched link saves exactly as written.
    private let original: (kind: Kind, value: String, matcher: URLMatcher?)

    public init(rule: Rule) {
        id = rule.id
        name = rule.name ?? ""
        enabled = rule.enabled
        kind = rule.matcher.flatMap { Kind(rawValue: $0.kind) } ?? .any
        value = rule.matcher?.value ?? ""
        sourceApps = rule.sourceApps ?? []
        useTime = rule.time != nil
        days = rule.time?.days ?? [1, 2, 3, 4, 5]
        from = rule.time?.from ?? ClockTime(hour: 9, minute: 0)
        to = rule.time?.to ?? ClockTime(hour: 17, minute: 0)
        target = rule.target
        original = (kind, value, rule.matcher)
    }

    public static func == (a: RuleDraft, b: RuleDraft) -> Bool {
        a.id == b.id && a.name == b.name && a.enabled == b.enabled && a.kind == b.kind && a.value == b.value
            && a.sourceApps == b.sourceApps && a.useTime == b.useTime && a.days == b.days && a.from == b.from
            && a.to == b.to && a.target == b.target && a.original.kind == b.original.kind
            && a.original.value == b.original.value && a.original.matcher == b.original.matcher
    }

    /// Kind and value are as loaded (switching away and back counts as untouched).
    private var linkUnchanged: Bool { kind == original.kind && value == original.value }

    /// Source app or time is set, so "More conditions" starts open.
    public var hasMoreConditions: Bool { !sourceApps.isEmpty || useTime }

    private var trimmed: String { value.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// What a domain or host value is saved as, when that differs from what
    /// was typed (a pasted link becomes its host).
    public var savedValue: String? {
        guard kind == .domain || kind == .host, !trimmed.isEmpty, !linkUnchanged else { return nil }
        let host = URLMatcher.hostValue(trimmed)
        return host == trimmed ? nil : host
    }

    public var matcher: URLMatcher? {
        if linkUnchanged { return original.matcher }
        return switch kind {
        case .any: nil
        case .domain: .domain(URLMatcher.hostValue(trimmed))
        case .host: .host(URLMatcher.hostValue(trimmed))
        case .prefix: .prefix(trimmed)
        case .regex: .regex(trimmed)
        }
    }

    public var rule: Rule {
        Rule(
            id: id,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : name,
            enabled: enabled,
            sourceApps: sourceApps.isEmpty ? nil : sourceApps,
            matcher: matcher,
            time: useTime ? TimeCondition(days: days, from: from, to: to) : nil,
            target: target
        )
    }

    public var problems: [Field: String] {
        var problems: [Field: String] = [:]
        if kind == .any, sourceApps.isEmpty, !useTime {
            problems[.conditions] = "Add a link, an app or a time."
        }
        if let m = matcher, m.value.isEmpty {
            problems[.link] = "Enter what the link should match."
        } else if case .regex(let pattern) = matcher, (try? NSRegularExpression(pattern: pattern)) == nil {
            problems[.link] = "That regular expression isn't valid."
        }
        if useTime, days.isEmpty { problems[.days] = "Pick at least one day." }
        if target.isEmpty { problems[.target] = "Pick a target." }
        return problems
    }
}
