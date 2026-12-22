import Foundation
import Testing
@testable import URLyBirdBrowsers

@Suite struct ParserTests {
    @Test func iniParse() {
        let sections = INI.parse(Fixture.string("zen-profiles.ini"))
        #expect(sections.map(\.section) == ["Install6ED35B3CA1B5D3AF", "Profile1", "Profile0", "General"])
        #expect(sections[2].values["Name"] == "Default (release)")
        #expect(sections[2].values["Path"] == "Profiles/1ggpcqsy.Default (release)")
        #expect(INI.parse("; comment\n\n[A]\n# c\nk = v\n").first?.values == ["k": "v"])
    }

    @Test func localStateProfiles() {
        let profiles = ChromiumLocalState.profiles(Fixture.data("chrome-local-state.json"))
        #expect(profiles.map(\.dir) == ["Default", "Profile 1"])
        #expect(profiles.map(\.name) == ["Personal", "Client X"])
        #expect(ChromiumLocalState.profiles(Data("nope".utf8)).isEmpty)
    }

    @Test func containersParse() {
        let containers = Containers.parse(Fixture.data("containers.json"))
        #expect(containers.map(\.name) == ["Personal", "Work", "Banking", "Shopping", "Client X"])
        #expect(containers.map(\.id) == [1, 2, 3, 4, 6])
        #expect(Containers.parse(Data("{}".utf8)).isEmpty)
    }
}
