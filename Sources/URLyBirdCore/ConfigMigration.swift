import Foundation

/// One-off rewrites of older configs.
public enum ConfigMigration {
    /// Version 2: Firefox-family and Zen targets always name their profile.
    /// Version 1 left the default profile out, so a new default profile
    /// silently re-pointed every target. `defaults` maps a bundle id to the
    /// name of its default profile on this Mac; apps not in it are left as
    /// they are (the catalog's default-profile fallback covers them).
    /// Entries that end up the same are merged, keeping the first.
    public static func nameDefaultProfiles(_ config: Config, defaults: [String: String]) -> Config {
        var next = config
        next.version = max(config.version, 2)

        func named(_ target: Target) -> Target {
            guard target.params["profile"] == nil, let profile = defaults[target.app] else { return target }
            var target = target
            target.params["profile"] = profile
            return target
        }

        var seen = Set<String>()
        next.targets = config.targets.compactMap { entry in
            var entry = entry
            entry.target = named(entry.target)
            return seen.insert(entry.target.id).inserted ? entry : nil
        }
        next.rules = config.rules.map { rule in
            var rule = rule
            if let target = Target(id: rule.target) { rule.target = named(target).id }
            return rule
        }
        return next
    }
}
