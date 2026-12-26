import Testing
@testable import URLyBirdCore

@Suite struct ListInputTests {
    @Test func splitsOnCommasSpacesAndNewlines() {
        let r = ListInput.add("si, ref\nfbclid  ", to: [])
        #expect(r.values == ["si", "ref", "fbclid"])
        #expect(r.duplicate == nil)
    }

    @Test func ignoresEmptiesAndDuplicates() {
        let r = ListInput.add(" , ref, si, ref", to: ["si"])
        #expect(r.values == ["si", "ref"])
        #expect(r.duplicate == "si")
        #expect(ListInput.add("   ", to: ["si"]).values == ["si"])
    }

    @Test func normalisesBeforeComparing() {
        let r = ListInput.add("https://www.example.com/x, example.org", to: ["example.org"], normalize: URLMatcher.hostValue)
        #expect(r.values == ["example.org", "www.example.com"])
        #expect(r.duplicate == "example.org")
    }
}
