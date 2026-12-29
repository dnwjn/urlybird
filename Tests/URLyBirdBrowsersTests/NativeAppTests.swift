import Foundation
import Testing
import URLyBirdCore
@testable import URLyBirdBrowsers

private func u(_ s: String) -> URL { URL(string: s)! }

private func transform(_ bundleId: String, _ url: String) -> URL? {
    NativeAppAdapter.presets.first { $0.bundleId == bundleId }!.transform(u(url))
}

@Suite struct NativeAppTests {
    @Test func zoomTransform() {
        #expect(transform("us.zoom.xos", "https://us02web.zoom.us/j/123456789?pwd=abc")
            == u("zoommtg://us02web.zoom.us/join?action=join&confno=123456789&pwd=abc"))
        #expect(transform("us.zoom.xos", "https://zoom.us/j/987") == u("zoommtg://zoom.us/join?action=join&confno=987"))
        #expect(transform("us.zoom.xos", "https://zoom.us/pricing") == nil)
    }

    @Test func spotifyTransform() {
        #expect(transform("com.spotify.client", "https://open.spotify.com/intl-nl/track/4uLU6hMCjMI75M1A2tKUQC?si=x")
            == u("spotify:track:4uLU6hMCjMI75M1A2tKUQC"))
        #expect(transform("com.spotify.client", "https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M")
            == u("spotify:playlist:37i9dQZF1DXcBWIGoYBM5M"))
        #expect(transform("com.spotify.client", "https://open.spotify.com/") == nil)
    }

    @Test func teamsTransform() {
        #expect(transform("com.microsoft.teams2", "https://teams.microsoft.com/l/meetup-join/19%3Aabc/0?context=x")
            == u("msteams:/l/meetup-join/19%3Aabc/0?context=x"))
    }

    /// Notion only registers `notion://`, the form its own "Open in app" uses.
    @Test func notionTransform() {
        #expect(transform("notion.id", "https://www.notion.so/team/Page-abc123?pvs=4")
            == u("notion://www.notion.so/team/Page-abc123?pvs=4"))
        #expect(transform("notion.id", "https://notion.so/Page-abc123") == u("notion://www.notion.so/Page-abc123"))
        #expect(transform("notion.id", "https://acme.notion.site/Page-abc123") == nil)
        // Public notion.site pages aren't suggested for the app.
        let rules = NativeAppAdapter.suggestedRules(installed: [app("notion.id", "Notion")])
        #expect(rules.map(\.matcher) == [.domain("notion.so")])
    }

    @Test func launchUsesTransformOrOriginal() {
        let zoom = app("us.zoom.xos", "zoom.us")
        let adapter = NativeAppAdapter()
        let target = Target(app: "us.zoom.xos")
        #expect(adapter.launchCommand(for: u("https://zoom.us/j/1"), target: target, app: zoom, files: InMemoryFileReader())
            == .open(url: u("zoommtg://zoom.us/join?action=join&confno=1"), app: zoom.bundleURL))
        #expect(adapter.launchCommand(for: u("https://zoom.us/pricing"), target: target, app: zoom, files: InMemoryFileReader())
            == .open(url: u("https://zoom.us/pricing"), app: zoom.bundleURL))
        #expect(adapter.discoverTargets(for: zoom, files: InMemoryFileReader())
            == [DiscoveredTarget(target: target, label: "Zoom")])
    }

    @Test func suggestedRulesOnlyForInstalled() {
        let rules = NativeAppAdapter.suggestedRules(installed: [app("us.zoom.xos", "zoom.us"), app("com.apple.Safari", "Safari")])
        #expect(rules.count == 1)
        #expect(rules[0].matcher == .domain("zoom.us"))
        #expect(rules[0].target == "us.zoom.xos")
        #expect(rules[0].name == "Zoom links")
    }

    @Test func registryUsesAppAdapter() {
        #expect(BrowserRegistry().adapter(for: app("us.zoom.xos", "zoom.us")).id == "app")
    }
}
