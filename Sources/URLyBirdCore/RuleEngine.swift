import Foundation

extension URLMatcher {
    public func matches(_ url: URL) -> Bool {
        switch self {
        case .host(let value):
            guard let host = url.host?.lowercased() else { return false }
            return host == value.lowercased()
        case .domain(let value):
            guard let host = url.host?.lowercased() else { return false }
            let domain = value.lowercased()
            return host == domain || host.hasSuffix("." + domain)
        case .prefix(let value):
            return Self.normalized(url.absoluteString).hasPrefix(Self.normalized(value))
        case .regex(let pattern):
            guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
            let s = url.absoluteString
            return regex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
        }
    }

    /// Lowercases scheme and host only; path and query stay case-sensitive.
    private static func normalized(_ s: String) -> String {
        guard var c = URLComponents(string: s), c.scheme != nil else { return s }
        c.scheme = c.scheme?.lowercased()
        if let host = c.host { c.host = host.lowercased() }
        return c.string ?? s
    }
}

extension TimeCondition {
    public func contains(_ date: Date, calendar: Calendar) -> Bool {
        let parts = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = parts.weekday, let hour = parts.hour, let minute = parts.minute else { return false }
        let day = (weekday + 5) % 7 + 1 // Calendar: 1 = Sunday → ISO: 1 = Monday
        let previousDay = day == 1 ? 7 : day - 1
        let now = hour * 60 + minute

        if from == to { return days.contains(day) }
        if from < to { return days.contains(day) && now >= from.minutes && now < to.minutes }
        // Crosses midnight: evening part belongs to the listed day, early part to the day after.
        return (days.contains(day) && now >= from.minutes) || (days.contains(previousDay) && now < to.minutes)
    }
}

extension Rule {
    /// The rule created by "always open <host> here" in the picker.
    public static func always(host: String, target: Target) -> Rule {
        let bare = host.lowercased().hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return Rule(name: "Always \(host)", matcher: .domain(bare), target: target.id)
    }

    var hasConditions: Bool { sourceApps != nil || matcher != nil || time != nil }
}

public enum RuleEngine {
    /// The first enabled rule whose set conditions all match. Rules with no
    /// conditions never match, so an empty rule can't swallow every link.
    public static func firstMatch(
        in rules: [Rule],
        url: URL,
        sourceApp: String?,
        date: Date,
        calendar: Calendar,
        where accept: (Rule) -> Bool = { _ in true }
    ) -> Rule? {
        rules.first { rule in
            guard rule.enabled, rule.hasConditions else { return false }
            if let apps = rule.sourceApps {
                guard let sourceApp, apps.contains(sourceApp) else { return false }
            }
            if let matcher = rule.matcher, !matcher.matches(url) { return false }
            if let time = rule.time, !time.contains(date, calendar: calendar) { return false }
            return accept(rule)
        }
    }
}
