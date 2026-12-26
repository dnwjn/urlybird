import Foundation
import Testing
@testable import URLyBirdCore

private func u(_ s: String) -> URL { URL(string: s)! }

private let calendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    return c
}()

private let zenWork = Target(app: "app.zen-browser.zen", params: ["container": "Work", "space": "Work"])
private let safari = Target(app: "com.apple.Safari")
private let chrome = Target(app: "com.google.Chrome")

private func discovered(_ targets: Target...) -> [DiscoveredTarget] {
    targets.map { DiscoveredTarget(target: $0, label: "L:" + $0.app) }
}

private func request(_ url: String, mode: LinkMode = .click, forcePicker: Bool = false) -> LinkRequest {
    LinkRequest(url: u(url), sourceApp: "com.tinyspeck.slackmacgap", date: Date(), mode: mode, forcePicker: forcePicker)
}

private func config(rules: [Rule], entries: [TargetEntry] = []) -> Config {
    Config(targets: entries, rules: rules)
}

private let githubToWork = Rule(matcher: .domain("github.com"), target: zenWork.id)

@Suite struct RouterTests {
    @Test func mergeKeepsConfigOrderAppendsNew() {
        let entries = [TargetEntry(target: chrome), TargetEntry(target: safari, label: "Safari!")]
        let items = Catalog.merge(entries: entries, discovered: discovered(safari, chrome, zenWork))
        #expect(items.map(\.id) == [chrome.id, safari.id, zenWork.id])
        #expect(items.allSatisfy { $0.available })
        #expect(items[1].label == "Safari!")
        #expect(items[0].label == "L:com.google.Chrome")
    }

    @Test func mergeMarksMissingUnavailable() {
        let gone = Target(app: "com.example.gone")
        let labelled = Target(app: "com.example.labelled")
        let entries = [TargetEntry(target: gone), TargetEntry(target: labelled, label: "Old", hidden: true, hotkey: "o")]
        let items = Catalog.merge(entries: entries, discovered: discovered(safari))
        #expect(items.map(\.id) == [gone.id, labelled.id, safari.id])
        #expect(items[0].available == false)
        #expect(items[0].label == "com.example.gone")
        #expect(items[1].label == "Old")
        #expect(items[1].hidden == true)
        #expect(items[1].hotkey == "o")
    }

    @Test func defaultLabelComesFromDiscoveryOrApp() {
        let found = [DiscoveredTarget(target: Target(app: "a.b"), label: "Browser")]
        #expect(Catalog.defaultLabel(for: Target(app: "a.b"), discovered: found) == "Browser")
        #expect(Catalog.defaultLabel(for: Target(app: "x.y"), discovered: found) == "x.y")
    }

    @Test func entriesDropDefaultLabels() {
        let items = Catalog.merge(entries: [TargetEntry(target: safari, label: "Safari!")], discovered: discovered(safari, chrome))
        let entries = Catalog.entries(from: items, discovered: discovered(safari, chrome))
        #expect(entries.map(\.label) == ["Safari!", nil])
    }

    @Test func entriesDontStoreFallbackLabelOfMissingApp() {
        // Edge in the Trash: shown under its bundle id, saved (e.g. by a rescan)
        // without that placeholder, so its real name returns once it's back.
        let gone = Target(app: "com.microsoft.edgemac")
        let labelled = Target(app: "com.example.labelled")
        let entries = [TargetEntry(target: gone), TargetEntry(target: labelled, label: "Old")]
        let items = Catalog.merge(entries: entries, discovered: discovered(safari))
        let saved = Catalog.entries(from: items, discovered: discovered(safari))
        #expect(saved.map(\.label) == [nil, "Old", nil])
        let restored = Catalog.merge(entries: saved, discovered: discovered(safari, gone))
        #expect(restored.first { $0.target == gone }?.label == "L:com.microsoft.edgemac")
    }

    @Test func clickWithMatchingRuleOpens() {
        let catalog = Catalog.merge(entries: [], discovered: discovered(zenWork, safari))
        let result = Router.decide(request("https://github.com/example?utm_source=slack"), config: config(rules: [githubToWork]), catalog: catalog, calendar: calendar)
        #expect(result.decision == .open(zenWork))
        #expect(result.refined.absoluteString == "https://github.com/example")
    }

    @Test func ruleMatchesRefinedURL() {
        let wrapped = "https://eur01.safelinks.protection.outlook.com/?url=https%3A%2F%2Fgithub.com%2Fx&data=1"
        let catalog = Catalog.merge(entries: [], discovered: discovered(zenWork))
        let result = Router.decide(request(wrapped), config: config(rules: [githubToWork]), catalog: catalog, calendar: calendar)
        #expect(result.decision == .open(zenWork))
        #expect(result.refined.absoluteString == "https://github.com/x")
    }

    @Test func noRuleShowsPicker() {
        let catalog = Catalog.merge(entries: [], discovered: discovered(zenWork))
        let result = Router.decide(request("https://example.com"), config: config(rules: [githubToWork]), catalog: catalog, calendar: calendar)
        #expect(result.decision == .pick(preselected: nil))
    }

    @Test func forcePickerPreselects() {
        let catalog = Catalog.merge(entries: [], discovered: discovered(zenWork))
        let result = Router.decide(request("https://github.com", forcePicker: true), config: config(rules: [githubToWork]), catalog: catalog, calendar: calendar)
        #expect(result.decision == .pick(preselected: zenWork))
    }

    @Test func paletteNeverAutoOpens() {
        let catalog = Catalog.merge(entries: [], discovered: discovered(zenWork))
        let palette = Router.decide(request("https://github.com", mode: .palette), config: config(rules: [githubToWork]), catalog: catalog, calendar: calendar)
        #expect(palette.decision == .pick(preselected: zenWork))
        let reopen = Router.decide(request("https://github.com", mode: .reopen), config: config(rules: [githubToWork]), catalog: catalog, calendar: calendar)
        #expect(reopen.decision == .pick(preselected: zenWork))
    }

    @Test func unavailableTargetFallsBackToPicker() {
        let catalog = Catalog.merge(entries: [TargetEntry(target: zenWork)], discovered: discovered(safari))
        let result = Router.decide(request("https://github.com"), config: config(rules: [githubToWork]), catalog: catalog, calendar: calendar)
        #expect(result.decision == .pick(preselected: nil))
    }

    @Test func missingTargetFallsThroughToNextRule() {
        // Per-Mac fallback: Zen · Work on the Mac that has it, Safari elsewhere.
        let fallback = Rule(matcher: .domain("github.com"), target: safari.id)
        let catalog = Catalog.merge(entries: [TargetEntry(target: zenWork)], discovered: discovered(safari))
        let rules = [githubToWork, fallback]
        let click = Router.decide(request("https://github.com"), config: config(rules: rules), catalog: catalog, calendar: calendar)
        #expect(click.decision == .open(safari))
        let palette = Router.decide(request("https://github.com", mode: .palette), config: config(rules: rules), catalog: catalog, calendar: calendar)
        #expect(palette.decision == .pick(preselected: safari))
    }

    @Test func firstAvailableRuleStillWins() {
        let other = Rule(matcher: .domain("github.com"), target: safari.id)
        let catalog = Catalog.merge(entries: [], discovered: discovered(zenWork, safari))
        let result = Router.decide(request("https://github.com"), config: config(rules: [githubToWork, other]), catalog: catalog, calendar: calendar)
        #expect(result.decision == .open(zenWork))
    }

    @Test func handWrittenTargetIdMatches() {
        let json = #"{"rules":[{"matcher":{"type":"domain","value":"github.com"},"target":"app.zen-browser.zen?space=Work&container=Work"}]}"#
        let config = try! ConfigCodec.decode(Data(json.utf8))
        let catalog = Catalog.merge(entries: [], discovered: discovered(zenWork))
        let result = Router.decide(request("https://github.com"), config: config, catalog: catalog, calendar: calendar)
        #expect(result.decision == .open(zenWork))
    }

    @Test func unknownTargetIdFallsBackToPicker() {
        let rule = Rule(matcher: .domain("github.com"), target: "com.example.gone")
        let catalog = Catalog.merge(entries: [], discovered: discovered(safari))
        let result = Router.decide(request("https://github.com"), config: config(rules: [rule]), catalog: catalog, calendar: calendar)
        #expect(result.decision == .pick(preselected: nil))
    }

    @Test func hiddenTargetStillOpensByRule() {
        let catalog = Catalog.merge(entries: [TargetEntry(target: zenWork, hidden: true)], discovered: discovered(zenWork))
        let result = Router.decide(request("https://github.com"), config: config(rules: [githubToWork]), catalog: catalog, calendar: calendar)
        #expect(result.decision == .open(zenWork))
    }
}
