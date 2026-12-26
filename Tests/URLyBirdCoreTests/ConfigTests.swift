import Foundation
import Testing
@testable import URLyBirdCore

@Suite struct ConfigTests {
    @Test func targetIdRoundTrip() throws {
        let zen = Target(app: "app.zen-browser.zen", params: ["space": "Work", "container": "Work"])
        #expect(zen.id == "app.zen-browser.zen?container=Work&space=Work")
        #expect(Target(id: zen.id) == zen)

        #expect(Target(id: "com.apple.Safari")?.params == [:])
        #expect(Target(id: "com.apple.Safari")?.app == "com.apple.Safari")

        let chrome = Target(app: "com.google.Chrome", params: ["profile": "Client X"])
        #expect(chrome.id == "com.google.Chrome?profile=Client%20X")

        let amp = Target(app: "com.google.Chrome", params: ["profile": "Client & Co"])
        #expect(amp.id == "com.google.Chrome?profile=Client%20%26%20Co")
        #expect(Target(id: amp.id) == amp)
    }

    @Test func configRoundTrip() throws {
        let zenWork = Target(app: "app.zen-browser.zen", params: ["container": "Work"])
        var config = Config()
        config.targets = [TargetEntry(target: zenWork, label: "Work", hidden: false, hotkey: "w")]
        config.rules = [
            Rule(
                name: "GitHub at work",
                sourceApps: ["com.tinyspeck.slackmacgap"],
                matcher: .domain("github.com"),
                time: TimeCondition(
                    days: [1, 2, 3, 4, 5],
                    from: ClockTime(hour: 9, minute: 0),
                    to: ClockTime(hour: 17, minute: 0)
                ),
                target: zenWork.id
            ),
        ]
        let data = try ConfigCodec.encode(config)
        #expect(try ConfigCodec.decode(data) == config)
    }

    @Test func encodedOutputIsStable() throws {
        var config = Config()
        config.rules = [
            Rule(
                matcher: .domain("github.com"),
                time: TimeCondition(days: [1], from: ClockTime(hour: 9, minute: 0), to: ClockTime(hour: 17, minute: 30)),
                target: "com.apple.Safari"
            ),
        ]
        let a = try ConfigCodec.encode(config)
        let b = try ConfigCodec.encode(config)
        #expect(a == b)
        let text = String(decoding: a, as: UTF8.self)
        #expect(text.contains(#""from" : "09:00""#))
        #expect(text.contains(#""to" : "17:30""#))
        #expect(text.contains(#""type" : "domain""#))
    }

    @Test func missingKeysUseDefaults() throws {
        #expect(try ConfigCodec.decode(Data("{}".utf8)) == Config())

        let partial = try ConfigCodec.decode(Data(#"{"rules":[{"target":"com.apple.Safari"}]}"#.utf8))
        #expect(partial.rules.count == 1)
        #expect(partial.rules[0].enabled == true)
        #expect(partial.rules[0].target == "com.apple.Safari")
        #expect(partial.historyLimit == 200)
        #expect(partial.paletteHotkey == Hotkey(key: "l", modifiers: [.option, .command]))
        #expect(partial.showMenuBarItem == true)
    }

    @Test func handWrittenRuleTargetsAreCanonicalised() throws {
        let json = #"""
        {"rules":[
          {"target":"app.zen-browser.zen?space=Work&container=Work"},
          {"target":"com.google.Chrome?profile=Client X"},
          {"target":"com.google.Chrome?profile=Client%20%26%20Co"},
          {"target":"com.example.app?x=%ZZ"}
        ]}
        """#
        let rules = try ConfigCodec.decode(Data(json.utf8)).rules
        #expect(rules.map(\.target) == [
            "app.zen-browser.zen?container=Work&space=Work",
            "com.google.Chrome?profile=Client%20X",
            "com.google.Chrome?profile=Client%20%26%20Co",
            "com.example.app?x=%ZZ",
        ])
        #expect(Rule(target: "app.zen-browser.zen?space=Work&container=Work").target == "app.zen-browser.zen?container=Work&space=Work")
        var edited = Rule(target: "com.apple.Safari")
        edited.target = "app.zen-browser.zen?space=Work&container=Work"
        #expect(edited.target == "app.zen-browser.zen?container=Work&space=Work")
    }

    @Test func menuBarItemSettingRoundTrips() throws {
        var config = Config()
        config.showMenuBarItem = false
        let data = try ConfigCodec.encode(config)
        #expect(String(decoding: data, as: UTF8.self).contains(#""showMenuBarItem" : false"#))
        #expect(try ConfigCodec.decode(data).showMenuBarItem == false)
    }

    @Test func hotkeyValidation() {
        #expect(Hotkey.default.problem == nil)
        #expect(Hotkey(key: "u", modifiers: [.control, .option]).problem == nil)
        #expect(Hotkey(key: "7", modifiers: [.command, .shift]).problem == nil)
        #expect(Hotkey(key: "u", modifiers: [.control]).problem == nil)
        #expect(Hotkey(key: "l", modifiers: [.command]).problem?.contains("⌘ alone") == true) // would steal ⌘L
        #expect(Hotkey(key: "1", modifiers: [.command]).problem != nil)
        #expect(Hotkey(key: "l", modifiers: [.shift]).problem?.contains("⇧ alone") == true) // just typing
        #expect(Hotkey(key: "l", modifiers: []).problem == "Add ⌘, ⌥ or ⌃.")
        #expect(Hotkey(key: "é", modifiers: [.option]).problem?.contains("a-z") == true)  // no fixed key code
        #expect(Hotkey(key: "ab", modifiers: [.option]).problem != nil)
        #expect(Hotkey(key: "", modifiers: [.option]).problem != nil)
        #expect(Hotkey(key: "L", modifiers: [.option]).problem == nil)  // hand-written uppercase is fine
    }

    @Test func invalidJSONThrows() {
        #expect(throws: (any Error).self) { try ConfigCodec.decode(Data("{".utf8)) }
    }
}
