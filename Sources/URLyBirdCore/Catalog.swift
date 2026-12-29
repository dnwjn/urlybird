import Foundation

/// A target as shown in the picker and settings: config entry merged with
/// what was discovered on this Mac.
public struct CatalogItem: Identifiable, Equatable, Sendable {
    public var id: String { target.id }
    public var target: Target
    public var label: String
    public var hidden: Bool
    public var hotkey: String?
    /// False when the app/profile/container isn't on this Mac (greyed out, never deleted).
    public var available: Bool
    /// What actually opens: `target` itself, or for a profile that isn't on
    /// this Mac, the same container or space in the default profile.
    public var launchTarget: Target

    public init(
        target: Target, label: String, hidden: Bool = false, hotkey: String? = nil, available: Bool = true,
        launchTarget: Target? = nil
    ) {
        self.target = target
        self.label = label
        self.hidden = hidden
        self.hotkey = hotkey
        self.available = available
        self.launchTarget = launchTarget ?? target
    }

    public var entry: TargetEntry {
        TargetEntry(target: target, label: label, hidden: hidden, hotkey: hotkey)
    }
}

public enum Catalog {
    /// Config entries first (in config order), then newly discovered targets.
    public static func merge(entries: [TargetEntry], discovered: [DiscoveredTarget]) -> [CatalogItem] {
        let found = Dictionary(discovered.map { ($0.target.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<String>()
        // Discovered targets a config entry already opens through the fallback:
        // not listed again as new, but a config entry for them still is.
        var covered = Set<String>()
        var items: [CatalogItem] = []
        for entry in entries where seen.insert(entry.target.id).inserted {
            let match = found[entry.target.id] ?? defaultProfileMatch(for: entry.target, in: discovered)
            if let match { covered.insert(match.target.id) }
            items.append(CatalogItem(
                target: entry.target,
                label: entry.label ?? match?.label ?? fallbackLabel(entry.target),
                hidden: entry.hidden,
                hotkey: entry.hotkey,
                available: match != nil,
                launchTarget: match?.target
            ))
        }
        for d in discovered where !covered.contains(d.target.id) && seen.insert(d.target.id).inserted {
            items.append(CatalogItem(target: d.target, label: d.label))
        }
        return items
    }

    /// For a target with no profile, or a profile that isn't on this Mac: the
    /// default profile's target with the same other params. Only browsers that
    /// mark a default profile (Firefox family, Zen) have one.
    static func defaultProfileMatch(for target: Target, in discovered: [DiscoveredTarget]) -> DiscoveredTarget? {
        let ofApp = discovered.filter { $0.target.app == target.app }
        if let profile = target.params["profile"], ofApp.contains(where: { $0.target.params["profile"] == profile }) {
            return nil
        }
        var rest = target.params
        rest["profile"] = nil
        return ofApp.first { d in
            var params = d.target.params
            params["profile"] = nil
            return d.isDefaultProfile && params == rest
        }
    }

    /// The name a target has when the user hasn't renamed it.
    public static func defaultLabel(for target: Target, discovered: [DiscoveredTarget]) -> String {
        discovered.first { $0.target.id == target.id }?.label ?? fallbackLabel(target)
    }

    /// Shown for a target whose app isn't on this Mac.
    static func fallbackLabel(_ target: Target) -> String { target.app }

    /// Config entries for `items`. A label equal to the default is stored as
    /// nil, so it follows the app's own name. For a target missing on this Mac
    /// the default is the bundle id placeholder, which must never be saved, or
    /// it would replace the real name once the app is back.
    public static func entries(from items: [CatalogItem], discovered: [DiscoveredTarget]) -> [TargetEntry] {
        let defaults = Dictionary(discovered.map { ($0.target.id, $0.label) }, uniquingKeysWith: { a, _ in a })
        return items.map { item in
            TargetEntry(
                target: item.target,
                label: item.label == (defaults[item.id] ?? fallbackLabel(item.target)) ? nil : item.label,
                hidden: item.hidden,
                hotkey: item.hotkey?.isEmpty == true ? nil : item.hotkey
            )
        }
    }
}
