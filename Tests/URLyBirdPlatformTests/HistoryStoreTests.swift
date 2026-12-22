import Foundation
import Testing
import URLyBirdCore
@testable import URLyBirdPlatform

@MainActor @Suite struct HistoryStoreTests {
    @Test func historyPersists() {
        let file = tempDir().appending(path: "history.json")
        let url = URL(string: "https://example.com")!
        let store = HistoryStore(fileURL: file)
        store.add(HistoryEntry(date: Date(), sourceApp: "s", original: url, refined: url, target: nil), limit: 10)

        let reopened = HistoryStore(fileURL: file)
        #expect(reopened.history.entries.count == 1)
        #expect(reopened.history.entries.first?.sourceApp == "s")

        reopened.clear()
        #expect(HistoryStore(fileURL: file).history.entries.isEmpty)
    }

    @Test func corruptHistoryStartsEmpty() throws {
        let file = tempDir().appending(path: "history.json")
        try Data("garbage".utf8).write(to: file)
        #expect(HistoryStore(fileURL: file).history.entries.isEmpty)
    }
}
