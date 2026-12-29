import Testing
@testable import URLyBirdCore

@Suite struct AppVersionTests {
    @Test func displayShowsVersionAndBuild() {
        let v = AppVersion(info: ["CFBundleShortVersionString": "0.2.0", "CFBundleVersion": "57"])
        #expect(v.short == "0.2.0")
        #expect(v.build == "57")
        #expect(v.display == "0.2.0 (57)")
    }

    @Test func releaseBuildsLinkToTheirRelease() {
        let v = AppVersion(info: ["CFBundleShortVersionString": "0.2.0", "CFBundleVersion": "57"])
        #expect(v.releasePage?.absoluteString == "https://github.com/dnwjn/urlybird/releases/tag/v0.2.0")
        #expect(AppVersion(info: ["CFBundleShortVersionString": "0.0.0-dev"]).releasePage == nil)
        #expect(AppVersion(info: [:]).releasePage == nil)
    }

    @Test func missingKeysFallBackToDev() {
        #expect(AppVersion(info: [:]).display == "0.0.0-dev (0)")
    }
}
