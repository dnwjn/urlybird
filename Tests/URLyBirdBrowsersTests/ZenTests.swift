import Foundation
import Testing
import URLyBirdCore
@testable import URLyBirdBrowsers

private let sessionsJSON = Data(#"{"spaces":[{"name":"Personal","containerTabId":0,"position":1,"uuid":"{a}"},{"name":"Work","containerTabId":2,"uuid":"{b}"}],"tabs":[],"folders":[]}"#.utf8)

@Suite struct ZenTests {
    let zen = app("app.zen-browser.zen", "Zen")
    let url = URL(string: "https://example.com/a?b=1&c=2#frag")!
    let profileDir = "zen/Profiles/1ggpcqsy.Default (release)"

    func files(withSessions: Bool = true) -> InMemoryFileReader {
        var f = InMemoryFileReader()
        f.put(appSupport: "zen/profiles.ini", Fixture.data("zen-profiles.ini"))
        f.put(appSupport: "\(profileDir)/containers.json", Fixture.data("containers.json"))
        if withSessions { f.put(appSupport: "\(profileDir)/zen-sessions.jsonlz4", MozLZ4.encode(sessionsJSON)!) }
        return f
    }

    @Test func mozLZ4RoundTrip() {
        let encoded = MozLZ4.encode(sessionsJSON)!
        #expect(encoded.prefix(8) == Data("mozLz40\0".utf8))
        #expect(MozLZ4.decode(encoded) == sessionsJSON)
        #expect(MozLZ4.decode(Data("notLz40\0aaaaaaaa".utf8)) == nil)
        #expect(MozLZ4.decode(Data()) == nil)
    }

    @Test func zenSessionsSpaces() {
        #expect(ZenSessions.spaces(sessionsJSON) == [ZenSpace(name: "Personal", containerId: 0), ZenSpace(name: "Work", containerId: 2)])
        #expect(ZenSessions.spaces(Data("[]".utf8)).isEmpty)
    }

    @Test func zenDiscovery() {
        let targets = ZenAdapter().discoverTargets(for: zen, files: files())
        let byLabel = Dictionary(uniqueKeysWithValues: targets.map { ($0.label, $0.target) })
        #expect(targets.map(\.label) == [
            "Zen",
            "Zen · Work",
            "Zen · Personal (container)",
            "Zen · Banking (container)",
            "Zen · Shopping (container)",
            "Zen · Client X (container)",
            "Zen · Default Profile",
        ])
        let main = "Default (release)"
        #expect(byLabel["Zen"] == Target(app: "app.zen-browser.zen", params: ["profile": main]))
        #expect(byLabel["Zen · Work"] == Target(app: "app.zen-browser.zen", params: ["profile": main, "container": "Work", "space": "Work"]))
        #expect(byLabel["Zen · Client X (container)"] == Target(app: "app.zen-browser.zen", params: ["profile": main, "container": "Client X"]))
        #expect(targets.map(\.isDefaultProfile) == [true, true, true, true, true, true, false])
        #expect(byLabel["Zen · Default Profile"] == Target(app: "app.zen-browser.zen", params: ["profile": "Default Profile"]))
    }

    @Test func zenDiscoveryWithoutSessions() {
        let labels = ZenAdapter().discoverTargets(for: zen, files: files(withSessions: false)).map(\.label)
        #expect(labels.contains("Zen · Work (container)"))
        #expect(!labels.contains("Zen · Work"))
    }

    @Test func containerURLEncodesStrictly() {
        let ext = ZenAdapter.containerURL(container: "Client X", url: url)
        #expect(ext.absoluteString == "ext+container:name=Client%20X&url=https%3A%2F%2Fexample.com%2Fa%3Fb%3D1%26c%3D2%23frag")

        for original in ["https://example.com/a?b=1&c=2#frag", "https://example.com/caf%C3%A9?q=%C3%A9&x=a=b"] {
            let ext = ZenAdapter.containerURL(container: "Work", url: URL(string: original)!)
            let urlPart = ext.absoluteString.components(separatedBy: "&url=")[1]
            #expect(urlPart.removingPercentEncoding == original)
        }
    }

    @Test func zenLaunch() {
        let adapter = ZenAdapter()
        let work = Target(app: "app.zen-browser.zen", params: ["container": "Work", "space": "Work"])
        let ext = ZenAdapter.containerURL(container: "Work", url: url)
        #expect(adapter.launchCommand(for: url, target: work, app: zen, files: files()) == .open(url: ext, app: zen.bundleURL))
        var namedDefault = work
        namedDefault.params["profile"] = "Default (release)"
        #expect(adapter.launchCommand(for: url, target: namedDefault, app: zen, files: files()) == .open(url: ext, app: zen.bundleURL))

        var otherProfile = work
        otherProfile.params["profile"] = "Default Profile"
        #expect(adapter.launchCommand(for: url, target: otherProfile, app: zen, files: files())
            == .launch(app: zen.bundleURL, args: ["-P", "Default Profile", ext.absoluteString]))

        #expect(adapter.launchCommand(for: url, target: Target(app: "app.zen-browser.zen"), app: zen, files: files())
            == .open(url: url, app: zen.bundleURL))
    }

    @Test func registryPrefersZenOverGecko() {
        #expect(BrowserRegistry().adapter(for: zen).id == "zen")
    }
}
