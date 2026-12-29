import Foundation
import Testing
@testable import URLyBirdCore

@Suite struct BugReportTests {
    @Test func prefillsTheBugForm() throws {
        let version = AppVersion(info: ["CFBundleShortVersionString": "0.2.0", "CFBundleVersion": "57"])
        let url = BugReport.url(version: version, macOS: "15.4.1")
        let parts = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(parts.scheme == "https")
        #expect(parts.host == "github.com")
        #expect(parts.path == "/dnwjn/urlybird/issues/new")
        #expect(parts.queryItems == [
            URLQueryItem(name: "template", value: "bug.yml"),
            URLQueryItem(name: "version", value: "0.2.0 (57)"),
            URLQueryItem(name: "macos", value: "15.4.1"),
        ])
    }
}
