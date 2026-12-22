import Foundation
import Testing
import URLyBirdCore
@testable import URLyBirdBrowsers

@Suite struct RegistryTests {
    let files = InMemoryFileReader()
    let url = URL(string: "https://example.com/")!

    @Test func registryFallsBackToGeneric() {
        let registry = BrowserRegistry()
        let orion = app("com.kagi.kagimacOS", "Orion")
        #expect(registry.adapter(for: orion).id == "generic")
        let targets = registry.discover(apps: [orion], files: files)
        #expect(targets == [DiscoveredTarget(target: Target(app: "com.kagi.kagimacOS"), label: "Orion")])
        #expect(registry.launchCommand(for: url, target: Target(app: "com.kagi.kagimacOS"), apps: [orion], files: files)
            == .open(url: url, app: orion.bundleURL))
    }

    @Test func safariTarget() {
        let registry = BrowserRegistry()
        let safari = app("com.apple.Safari", "Safari")
        #expect(registry.adapter(for: safari).id == "safari")
        #expect(registry.launchCommand(for: url, target: Target(app: "com.apple.Safari"), apps: [safari], files: files)
            == .open(url: url, app: safari.bundleURL))
    }

    @Test func launchForMissingAppIsNil() {
        let registry = BrowserRegistry()
        #expect(registry.launchCommand(for: url, target: Target(app: "com.apple.Safari"), apps: [], files: files) == nil)
    }
}
