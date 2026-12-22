import Foundation

public struct HistoryEntry: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var sourceApp: String?
    public var original: URL
    public var refined: URL
    /// `Target.id` the link was opened in, if any.
    public var target: String?

    public init(id: UUID = UUID(), date: Date, sourceApp: String?, original: URL, refined: URL, target: String?) {
        self.id = id
        self.date = date
        self.sourceApp = sourceApp
        self.original = original
        self.refined = refined
        self.target = target
    }
}

/// Recent links, newest first. Kept locally, never in the synced config.
public struct History: Codable, Equatable, Sendable {
    public private(set) var entries: [HistoryEntry]

    public init(entries: [HistoryEntry] = []) {
        self.entries = entries
    }

    public mutating func add(_ entry: HistoryEntry, limit: Int) {
        guard limit > 0 else {
            entries = []
            return
        }
        entries.insert(entry, at: 0)
        if entries.count > limit { entries.removeLast(entries.count - limit) }
    }

    /// Drop the oldest entries beyond `limit` (0 clears everything).
    public mutating func trim(to limit: Int) {
        if entries.count > max(limit, 0) { entries.removeLast(entries.count - max(limit, 0)) }
    }

    public mutating func clear() {
        entries = []
    }

    public func recent(_ n: Int) -> [HistoryEntry] {
        Array(entries.prefix(n))
    }

    /// Case-insensitive substring search on the refined URL; one hit per URL.
    public func search(_ query: String, max: Int = 20) -> [HistoryEntry] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return recent(max) }
        var seen = Set<String>()
        var hits: [HistoryEntry] = []
        for e in entries where e.refined.absoluteString.lowercased().contains(q) {
            guard seen.insert(e.refined.absoluteString).inserted else { continue }
            hits.append(e)
            if hits.count == max { break }
        }
        return hits
    }
}
