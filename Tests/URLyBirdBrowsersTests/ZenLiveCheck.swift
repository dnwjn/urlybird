import Foundation
import Testing
@testable import URLyBirdBrowsers

/// Reads this Mac's real Zen files. Run with `URLYBIRD_LIVE=1 swift test --filter ZenLiveCheck`.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["URLYBIRD_LIVE"] == "1"))
struct ZenLiveCheck {
    struct Disk: FileReader {
        let home = FileManager.default.homeDirectoryForCurrentUser
        func read(_ url: URL) -> Data? { try? Data(contentsOf: url) }
    }

    @Test func printsRealZenTargets() {
        let zen = InstalledApp(
            bundleId: "app.zen-browser.zen", name: "Zen",
            bundleURL: URL(fileURLWithPath: "/Applications/Zen.app"),
            executableURL: URL(fileURLWithPath: "/Applications/Zen.app/Contents/MacOS/zen")
        )
        let targets = ZenAdapter().discoverTargets(for: zen, files: Disk())
        for t in targets { print("LIVE:", t.label, "→", t.target.id) }
        #expect(targets.contains { $0.label == "Zen · Work" })
    }
}
