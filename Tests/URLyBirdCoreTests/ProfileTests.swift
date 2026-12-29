import Foundation
import Testing
@testable import URLyBirdCore

private let zen = "app.zen-browser.zen"

private func t(_ app: String, _ params: [String: String] = [:]) -> Target { Target(app: app, params: params) }

/// What Zen with a default profile "Main" and a second profile "Other" discovers.
private let discovered = [
    DiscoveredTarget(target: t(zen, ["profile": "Main"]), label: "Zen", isDefaultProfile: true),
    DiscoveredTarget(target: t(zen, ["profile": "Main", "container": "Work", "space": "Work"]), label: "Zen · Work", isDefaultProfile: true),
    DiscoveredTarget(target: t(zen, ["profile": "Other"]), label: "Zen · Other"),
    DiscoveredTarget(target: t("com.google.Chrome"), label: "Chrome"),
]

@Suite struct ProfileTests {
    @Test func exactMatchLaunchesItself() {
        let items = Catalog.merge(entries: [TargetEntry(target: discovered[1].target)], discovered: discovered)
        #expect(items[0].available)
        #expect(items[0].launchTarget == discovered[1].target)
    }

    /// Old configs (no profile) and configs from another Mac (a profile not
    /// here) open in this Mac's default profile, same container and space.
    @Test func missingProfileFallsBackToDefault() {
        let old = t(zen, ["container": "Work", "space": "Work"])
        let elsewhere = t(zen, ["profile": "Gone", "container": "Work", "space": "Work"])
        for target in [old, elsewhere] {
            let items = Catalog.merge(entries: [TargetEntry(target: target)], discovered: discovered)
            #expect(items[0].id == target.id)
            #expect(items[0].available)
            #expect(items[0].launchTarget == discovered[1].target)
            #expect(items[0].label == "Zen · Work")
            // The default profile's own Work target isn't listed a second time.
            #expect(items.filter { $0.label == "Zen · Work" }.count == 1)
        }
    }

    /// A shared config can list both a profile from another Mac and this Mac's
    /// own target for the same space: both stay, so rules on either still match.
    @Test func fallbackKeepsAnExactEntryToo() {
        let elsewhere = TargetEntry(target: t(zen, ["profile": "Gone", "container": "Work", "space": "Work"]))
        let here = TargetEntry(target: discovered[1].target)
        let items = Catalog.merge(entries: [elsewhere, here], discovered: discovered)
        #expect(items.prefix(2).map(\.id) == [elsewhere.target.id, here.target.id])
        #expect(items.prefix(2).map(\.available) == [true, true])
    }

    @Test func noFallbackWhenProfileExistsOrNoDefault() {
        // "Other" is on this Mac, it just has no Work container: stays missing.
        let other = t(zen, ["profile": "Other", "container": "Work"])
        #expect(Catalog.merge(entries: [TargetEntry(target: other)], discovered: discovered)[0].available == false)
        // No default-profile targets for Chrome: an unknown profile stays missing.
        let chrome = t("com.google.Chrome", ["profile": "Gone"])
        #expect(Catalog.merge(entries: [TargetEntry(target: chrome)], discovered: discovered)[0].available == false)
        // Other params must match exactly.
        let shopping = t(zen, ["container": "Shopping"])
        #expect(Catalog.merge(entries: [TargetEntry(target: shopping)], discovered: discovered)[0].available == false)
    }

    @Test func migrationNamesTheDefaultProfile() {
        let config = Config(
            targets: [
                TargetEntry(target: t(zen), label: "Browser", hotkey: "z"),
                TargetEntry(target: t(zen, ["container": "Work", "space": "Work"])),
                TargetEntry(target: t(zen, ["profile": "Main"])),
                TargetEntry(target: t("com.google.Chrome")),
            ],
            rules: [
                Rule(matcher: .domain("github.com"), target: t(zen, ["container": "Work", "space": "Work"]).id),
                Rule(matcher: .domain("google.com"), target: "com.google.Chrome"),
                Rule(matcher: .domain("x.com"), target: "?broken"),
            ]
        )
        let migrated = ConfigMigration.nameDefaultProfiles(config, defaults: [zen: "Main"])
        #expect(migrated.version == 2)
        #expect(migrated.targets.map(\.target.id) == [
            "app.zen-browser.zen?profile=Main",
            "app.zen-browser.zen?container=Work&profile=Main&space=Work",
            "com.google.Chrome",
        ])
        // The first of two entries that become the same keeps its label and letter.
        #expect(migrated.targets[0].label == "Browser")
        #expect(migrated.targets[0].hotkey == "z")
        #expect(migrated.rules.map(\.target) == [
            "app.zen-browser.zen?container=Work&profile=Main&space=Work", "com.google.Chrome", "?broken",
        ])
        #expect(ConfigMigration.nameDefaultProfiles(migrated, defaults: [zen: "Main"]) == migrated)
    }
}
