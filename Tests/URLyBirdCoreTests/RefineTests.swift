import Foundation
import Testing
@testable import URLyBirdCore

private func u(_ s: String) -> URL { URL(string: s)! }

private func safelinks(_ inner: String) -> String {
    let enc = inner.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
    return "https://eur01.safelinks.protection.outlook.com/?url=\(enc)&data=x&reserved=0"
}

@Suite struct RefineTests {
    @Test func unwrapsEachWrapper() {
        let cases: [(String, String)] = [
            ("https://eur01.safelinks.protection.outlook.com/?url=https%3A%2F%2Fexample.com%2Fa%3Fb%3D1&data=x",
             "https://example.com/a?b=1"),
            ("https://www.google.com/url?q=https://example.com/x&sa=D", "https://example.com/x"),
            ("https://www.google.com/url?url=https://example.com/y&sa=D", "https://example.com/y"),
            ("https://www.linkedin.com/redir/redirect?url=https%3A%2F%2Fexample.com%2Fli&urlhash=abc",
             "https://example.com/li"),
            ("https://l.facebook.com/l.php?u=https%3A%2F%2Fexample.com%2Ffb&h=AT0", "https://example.com/fb"),
            ("https://l.instagram.com/?u=https%3A%2F%2Fexample.com%2Fig&e=AT0", "https://example.com/ig"),
            ("https://www.youtube.com/redirect?event=video_description&q=https%3A%2F%2Fexample.com%2Fyt",
             "https://example.com/yt"),
            ("https://slack-redir.net/link?url=https%3A%2F%2Fexample.com%2Fsl", "https://example.com/sl"),
        ]
        for (input, expected) in cases {
            #expect(Unwrapper.unwrap(u(input)).absoluteString == expected, "\(input)")
        }
    }

    /// Final review I5: escapes inside the unwrapped target are not double-encoded.
    @Test func unwrapKeepsInnerEscapes() {
        let wrapped = u("https://www.google.com/url?q=https://example.com/x?a%3D%252F%26b%3D%C3%A9&sa=D")
        #expect(Unwrapper.unwrap(wrapped).absoluteString == "https://example.com/x?a=%2F&b=%C3%A9")
    }

    @Test func unwrapsGoogleOnItsOwnDomains() {
        for host in ["google.com", "www.google.nl", "www.google.co.uk", "google.com.au", "www.google.cat"] {
            let wrapped = u("https://\(host)/url?q=https://example.com/x&sa=D")
            #expect(Unwrapper.unwrap(wrapped).absoluteString == "https://example.com/x", "\(host)")
        }
    }

    @Test func doesNotUnwrapLookalikeGoogleHosts() {
        for host in ["google.evil.com", "www.google.evil.com", "google.com.evil.app", "google.co.evil", "google.xyz", "notgoogle.com"] {
            let wrapped = u("https://\(host)/url?q=https://example.com/x")
            #expect(Unwrapper.unwrap(wrapped) == wrapped, "\(host)")
        }
    }

    @Test func pathPrefixMatchesWholeSegments() {
        for path in ["/urlshortener", "/url2"] {
            let notARedirect = u("https://www.google.com\(path)?q=https://example.com/x")
            #expect(Unwrapper.unwrap(notARedirect) == notARedirect, "\(path)")
        }
        let deeper = u("https://www.linkedin.com/redir/redirect/x?url=https%3A%2F%2Fexample.com%2Fli")
        #expect(Unwrapper.unwrap(deeper).absoluteString == "https://example.com/li")
    }

    @Test func googleSearchIsNotARedirect() {
        let search = u("https://www.google.com/search?q=https://example.com")
        #expect(Unwrapper.unwrap(search) == search)
    }

    @Test func unwrapsNested() {
        let google = "https://www.google.com/url?q=https%3A%2F%2Fexample.com%2Fdeep&sa=D"
        #expect(Unwrapper.unwrap(u(safelinks(google))).absoluteString == "https://example.com/deep")
    }

    @Test func unwrapStopsAfterFiveRounds() {
        var s = "https://example.com/core"
        for _ in 0..<6 { s = safelinks(s) }
        let once = safelinks("https://example.com/core")
        #expect(Unwrapper.unwrap(u(s)).absoluteString == once)
    }

    @Test func unwrapIgnoresNonHTTPTargets() {
        for input in [
            "https://eur01.safelinks.protection.outlook.com/?url=javascript%3Aalert(1)",
            "https://eur01.safelinks.protection.outlook.com/?url=file%3A%2F%2F%2Fetc%2Fpasswd",
            "https://eur01.safelinks.protection.outlook.com/?url=notaurl",
        ] {
            #expect(Unwrapper.unwrap(u(input)) == u(input), "\(input)")
        }
    }

    @Test func normalURLUnchanged() {
        let url = u("https://github.com/example/repo?tab=readme#top")
        #expect(Unwrapper.unwrap(url) == url)
        #expect(Cleaner.clean(url, extraParams: [], exceptDomains: []) == url)
    }

    @Test func cleanRemovesTrackingKeepsRest() {
        let url = u("https://example.com/p?utm_source=x&id=1&UTM_Medium=y&fbclid=z#frag")
        #expect(Cleaner.clean(url, extraParams: [], exceptDomains: []).absoluteString == "https://example.com/p?id=1#frag")
    }

    @Test func cleanDropsEmptyQuery() {
        let url = u("https://example.com/?utm_source=x")
        #expect(Cleaner.clean(url, extraParams: [], exceptDomains: []).absoluteString == "https://example.com/")
    }

    @Test func cleanRespectsExceptionsAndExtras() {
        let tracked = u("https://example.com/?utm_source=x")
        #expect(Cleaner.clean(tracked, extraParams: [], exceptDomains: ["example.com"]) == tracked)
        let sub = u("https://sub.example.com/?utm_source=x")
        #expect(Cleaner.clean(sub, extraParams: [], exceptDomains: ["example.com"]) == sub)

        let yt = u("https://youtu.be/abc?si=abc&v=1")
        #expect(Cleaner.clean(yt, extraParams: ["si"], exceptDomains: []).absoluteString == "https://youtu.be/abc?v=1")
    }

    @Test func cleanKeepsEncoding() {
        let url = u("https://example.com/?q=a%20b%26c&utm_source=x")
        #expect(Cleaner.clean(url, extraParams: [], exceptDomains: []).absoluteString == "https://example.com/?q=a%20b%26c")
    }

    @Test func refinerHonorsToggles() {
        let wrapped = u(safelinks("https://example.com/a?utm_source=x&id=1"))

        let all = Refiner(settings: RefineSettings())
        #expect(all.refine(wrapped).absoluteString == "https://example.com/a?id=1")

        let noUnwrap = Refiner(settings: RefineSettings(unwrap: false))
        #expect(noUnwrap.refine(wrapped).host == "eur01.safelinks.protection.outlook.com")

        let noClean = Refiner(settings: RefineSettings(clean: false))
        #expect(noClean.refine(wrapped).absoluteString == "https://example.com/a?utm_source=x&id=1")
    }
}
