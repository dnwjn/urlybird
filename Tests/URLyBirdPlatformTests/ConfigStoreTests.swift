import Foundation
import Testing
import URLyBirdCore
@testable import URLyBirdPlatform

func tempDir() -> URL {
    let dir = FileManager.default.temporaryDirectory.appending(path: "urlybird-tests-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

/// Replace a file the way editors and chezmoi do: write elsewhere, rename over.
func atomicReplace(_ url: URL, with data: Data) {
    let tmp = url.deletingLastPathComponent().appending(path: ".tmp-\(UUID().uuidString)")
    try! data.write(to: tmp)
    #expect(rename(tmp.path, url.path) == 0)
}

@MainActor
func waitUntil(_ timeout: Duration = .seconds(3), _ condition: () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(50))
    }
    return condition()
}

@MainActor @Suite(.serialized) struct ConfigStoreTests {
    @Test func createsDefaultFile() {
        let file = tempDir().appending(path: "nested/config.json")
        let store = ConfigStore(fileURL: file, watch: false)
        #expect(store.config == Config())
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(store.loadError == nil)
    }

    @Test func reloadsOnExternalAtomicReplace() async throws {
        let file = tempDir().appending(path: "config.json")
        let store = ConfigStore(fileURL: file)
        var changed = Config()
        changed.historyLimit = 42
        atomicReplace(file, with: try ConfigCodec.encode(changed))
        #expect(await waitUntil { store.config.historyLimit == 42 })
    }

    @Test func invalidFileKeepsLastGood() async throws {
        let file = tempDir().appending(path: "config.json")
        let store = ConfigStore(fileURL: file)
        atomicReplace(file, with: Data("{".utf8))
        #expect(await waitUntil { store.loadError != nil })
        #expect(store.config == Config())

        var fixed = Config()
        fixed.historyLimit = 7
        atomicReplace(file, with: try ConfigCodec.encode(fixed))
        #expect(await waitUntil { store.loadError == nil && store.config.historyLimit == 7 })
    }

    @Test func updateWritesSortedPrettyJSON() throws {
        let file = tempDir().appending(path: "config.json")
        let store = ConfigStore(fileURL: file, watch: false)
        try store.update { $0.historyLimit = 50 }
        #expect(store.config.historyLimit == 50)
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(text.contains(#""historyLimit" : 50"#))
    }

    /// Final review C1: an unreadable file is never overwritten.
    /// Settings saving back what an external edit just loaded must not
    /// rewrite the file (it would reformat it under the user's editor).
    @Test func updateThatChangesNothingDoesNotWrite() throws {
        let file = tempDir().appending(path: "config.json")
        let handWritten = Data(#"{"historyLimit": 150, "rules": []}"#.utf8)
        try handWritten.write(to: file)
        let store = ConfigStore(fileURL: file, watch: false)
        let modified = try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date
        try store.update { $0.historyLimit = 150 }
        #expect(try Data(contentsOf: file) == handWritten)
        #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date == modified)
        try store.update { $0.historyLimit = 200 }
        #expect(store.config.historyLimit == 200)
        #expect(try Data(contentsOf: file) != handWritten)
    }

    @Test func updateRefusedWhileFileInvalidAtLaunch() throws {
        let file = tempDir().appending(path: "config.json")
        let bad = Data(#"{"rules":[{"matcher":{"type":"path","value":"x"},"target":"a"}]}"#.utf8)
        try bad.write(to: file)
        let store = ConfigStore(fileURL: file, watch: false)
        #expect(store.loadError != nil)
        #expect(throws: (any Error).self) { try store.update { $0.historyLimit = 1 } }
        #expect(try Data(contentsOf: file) == bad)
    }

    /// Final review C1: an external change not yet reloaded is the base of the next write.
    @Test func updateBuildsOnLatestFile() throws {
        let file = tempDir().appending(path: "config.json")
        let store = ConfigStore(fileURL: file, watch: false)
        var external = Config()
        external.historyLimit = 9
        try ConfigCodec.encode(external).write(to: file)
        try store.update { $0.refine.clean = false }
        let saved = try ConfigCodec.decode(Data(contentsOf: file))
        #expect(saved.historyLimit == 9)
        #expect(saved.refine.clean == false)
    }

    /// Final review I1: restoring the last good bytes clears the error.
    @Test func restoringLastGoodClearsError() async throws {
        let file = tempDir().appending(path: "config.json")
        let store = ConfigStore(fileURL: file)
        let good = try Data(contentsOf: file)
        atomicReplace(file, with: Data("{".utf8))
        #expect(await waitUntil { store.loadError != nil })
        atomicReplace(file, with: good)
        #expect(await waitUntil { store.loadError == nil })
    }

    /// Final review I2: in-place saves (nano, `cat >`) are picked up.
    @Test func reloadsOnInPlaceWrite() async throws {
        let file = tempDir().appending(path: "config.json")
        let store = ConfigStore(fileURL: file)
        var changed = Config()
        changed.historyLimit = 22
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: 0)
        try handle.write(contentsOf: ConfigCodec.encode(changed))
        try handle.close()
        #expect(await waitUntil { store.config.historyLimit == 22 })
    }
}
