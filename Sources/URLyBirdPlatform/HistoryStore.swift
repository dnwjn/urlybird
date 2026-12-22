import Foundation
import Observation
import URLyBirdCore

/// Recent links in `~/Library/Application Support/URLyBird/history.json` (local only).
@MainActor @Observable
public final class HistoryStore {
    public static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/URLyBird/history.json")
    }

    public let fileURL: URL
    public private(set) var history: History

    public init(fileURL: URL = HistoryStore.defaultURL) {
        self.fileURL = fileURL
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        history = (try? Data(contentsOf: fileURL)).flatMap { try? decoder.decode(History.self, from: $0) } ?? History()
    }

    public func add(_ entry: HistoryEntry, limit: Int) {
        history.add(entry, limit: limit)
        save()
    }

    public func trim(to limit: Int) {
        let before = history.entries.count
        history.trim(to: limit)
        if history.entries.count != before { save() }
    }

    public func clear() {
        history.clear()
        save()
    }

    private func save() {
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(history) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
