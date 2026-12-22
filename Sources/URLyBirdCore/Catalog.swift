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

    public init(target: Target, label: String, hidden: Bool = false, hotkey: String? = nil, available: Bool = true) {
        self.target = target
        self.label = label
        self.hidden = hidden
        self.hotkey = hotkey
        self.available = available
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
        var items: [CatalogItem] = []
        for entry in entries where seen.insert(entry.target.id).inserted {
            let match = found[entry.target.id]
            items.append(CatalogItem(
                target: entry.target,
                label: entry.label ?? match?.label ?? entry.target.app,
                hidden: entry.hidden,
                hotkey: entry.hotkey,
                available: match != nil
            ))
        }
        for d in discovered where seen.insert(d.target.id).inserted {
            items.append(CatalogItem(target: d.target, label: d.label))
        }
        return items
    }
}
