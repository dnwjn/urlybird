import Foundation
import Testing
import URLyBirdCore
@testable import URLyBirdBrowsers

@Suite struct ChromiumGeckoTests {
    let url = URL(string: "https://example.com/")!
    let chrome = app("com.google.Chrome", "Google Chrome")
    let firefox = app("org.mozilla.firefox", "Firefox")

    var chromeFiles: InMemoryFileReader {
        var f = InMemoryFileReader()
        f.put(appSupport: "Google/Chrome/Local State", Fixture.data("chrome-local-state.json"))
        return f
    }

    var firefoxFiles: InMemoryFileReader {
        var f = InMemoryFileReader()
        f.put(appSupport: "Firefox/profiles.ini", Fixture.data("zen-profiles.ini"))
        return f
    }

    @Test func chromiumDiscoversProfiles() {
        let targets = ChromiumAdapter().discoverTargets(for: chrome, files: chromeFiles)
        #expect(targets.map(\.target.id) == ["com.google.Chrome?profile=Personal", "com.google.Chrome?profile=Client%20X"])
        #expect(targets.map(\.label) == ["Google Chrome · Personal", "Google Chrome · Client X"])
    }

    @Test func chromiumSingleProfileHasNoParam() {
        var files = InMemoryFileReader()
        files.put(appSupport: "Google/Chrome/Local State", Data(#"{"profile":{"info_cache":{"Default":{"name":"Me"}}}}"#.utf8))
        #expect(ChromiumAdapter().discoverTargets(for: chrome, files: files)
            == [DiscoveredTarget(target: Target(app: "com.google.Chrome"), label: "Google Chrome")])
        #expect(ChromiumAdapter().discoverTargets(for: chrome, files: InMemoryFileReader())
            == [DiscoveredTarget(target: Target(app: "com.google.Chrome"), label: "Google Chrome")])
    }

    @Test func chromiumLaunchResolvesDir() {
        let adapter = ChromiumAdapter()
        let clientX = Target(app: "com.google.Chrome", params: ["profile": "Client X"])
        #expect(adapter.launchCommand(for: url, target: clientX, app: chrome, files: chromeFiles)
            == .launch(app: chrome.bundleURL, args: ["--profile-directory=Profile 1", "https://example.com/"]))
        let unknown = Target(app: "com.google.Chrome", params: ["profile": "Nope"])
        #expect(adapter.launchCommand(for: url, target: unknown, app: chrome, files: chromeFiles) == nil)
        #expect(adapter.launchCommand(for: url, target: Target(app: "com.google.Chrome"), app: chrome, files: chromeFiles)
            == .open(url: url, app: chrome.bundleURL))
    }

    @Test func geckoDefaultProfileHasNoParam() {
        let targets = GeckoAdapter().discoverTargets(for: firefox, files: firefoxFiles)
        #expect(targets.map(\.target.id) == ["org.mozilla.firefox", "org.mozilla.firefox?profile=Default%20Profile"])
        #expect(targets.map(\.label) == ["Firefox", "Firefox · Default Profile"])
    }

    @Test func geckoDefaultFallsBackToDefaultFlag() {
        var files = InMemoryFileReader()
        files.put(appSupport: "Firefox/profiles.ini", Data("[Profile0]\nName=work\nPath=Profiles/a.work\n\n[Profile1]\nName=main\nPath=Profiles/b.main\nDefault=1\n".utf8))
        let targets = GeckoAdapter().discoverTargets(for: firefox, files: files)
        #expect(targets.map(\.target.id) == ["org.mozilla.firefox", "org.mozilla.firefox?profile=work"])
    }

    @Test func geckoLaunch() {
        let adapter = GeckoAdapter()
        let other = Target(app: "org.mozilla.firefox", params: ["profile": "Default Profile"])
        #expect(adapter.launchCommand(for: url, target: other, app: firefox, files: firefoxFiles)
            == .launch(app: firefox.bundleURL, args: ["-P", "Default Profile", "https://example.com/"]))
        #expect(adapter.launchCommand(for: url, target: Target(app: "org.mozilla.firefox"), app: firefox, files: firefoxFiles)
            == .open(url: url, app: firefox.bundleURL))
    }

    @Test func registryPicksFamilyAdapter() {
        let registry = BrowserRegistry()
        #expect(registry.adapter(for: app("com.brave.Browser", "Brave Browser")).id == "chromium")
        #expect(registry.adapter(for: firefox).id == "gecko")
        #expect(registry.adapter(for: app("one.ablaze.floorp", "Floorp")).id == "gecko")
    }
}
