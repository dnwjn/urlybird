import Foundation
import Testing
@testable import URLyBirdCore

@Suite struct RuleDraftTests {
    private func draft(_ kind: RuleDraft.Kind, _ value: String) -> RuleDraft {
        var d = RuleDraft(rule: Rule(matcher: .domain(""), target: "a.b"))
        d.kind = kind
        d.value = value
        return d
    }

    @Test func roundTripKeepsEveryCondition() {
        let r = Rule(
            name: "Work", enabled: false, sourceApps: ["com.tinyspeck.slackmacgap"], matcher: .domain("github.com"),
            time: TimeCondition(days: [1, 3], from: ClockTime(hour: 22, minute: 0), to: ClockTime(hour: 2, minute: 0)),
            target: "app.zen-browser.zen?container=Work"
        )
        #expect(RuleDraft(rule: r).rule == r)
        #expect(RuleDraft(rule: r).hasMoreConditions)

        let plain = Rule(matcher: .regex("^https://x"), target: "a.b")
        #expect(RuleDraft(rule: plain).rule == plain)
        #expect(RuleDraft(rule: plain).hasMoreConditions == false)
    }

    @Test func newRuleDefaults() {
        let d = RuleDraft(rule: Rule(matcher: .domain(""), target: "a.b"))
        #expect(d.kind == .domain)
        #expect(d.days == [1, 2, 3, 4, 5])
        #expect(d.from == ClockTime(hour: 9, minute: 0))
        #expect(d.to == ClockTime(hour: 17, minute: 0))
        #expect(d.useTime == false)
    }

    @Test func savedAsOnlyForHostKinds() {
        var d = draft(.domain, "https://Docs.GitHub.com/en/x")
        #expect(d.savedValue == "docs.github.com")
        d.kind = .host
        #expect(d.savedValue == "docs.github.com")
        d.kind = .prefix
        #expect(d.savedValue == nil)
        #expect(d.value == "https://Docs.GitHub.com/en/x")
        d.kind = .regex
        #expect(d.savedValue == nil)
        #expect(draft(.domain, "github.com").savedValue == nil)
    }

    @Test func anyLinkNeedsAnotherCondition() {
        var d = draft(.any, "")
        #expect(d.problems[.conditions] == "Add a link, an app or a time.")
        #expect(d.matcher == nil)
        d.sourceApps = ["x.y"]
        #expect(d.problems.isEmpty)
    }

    @Test func invalidRegexIsAProblem() {
        #expect(draft(.regex, "(").problems[.link] == "That regular expression isn't valid.")
    }

    @Test func emptyValueAndDaysAndTarget() {
        var d = draft(.domain, " ")
        #expect(d.problems[.link] == "Enter what the link should match.")
        d.useTime = true
        d.days = []
        #expect(d.problems[.days] == "Pick at least one day.")
        d.target = ""
        #expect(d.problems[.target] == "Pick a target.")
    }

    /// Saving without touching the link keeps it exactly as written in config.json.
    @Test func unchangedLinkKeepsItsSpelling() {
        let domain = Rule(matcher: .domain("GitHub.com"), target: "a.b")
        var d = RuleDraft(rule: domain)
        #expect(d.rule == domain)
        #expect(d.savedValue == nil)
        d.kind = .host
        d.kind = .domain
        #expect(d.rule == domain)
        d.value = "GitHub.com/x"
        #expect(d.matcher == .domain("github.com"))

        let prefix = Rule(matcher: .prefix(" https://x.com/a "), target: "a.b")
        #expect(RuleDraft(rule: prefix).rule == prefix)
    }

    @Test func blankNameIsNoName() {
        var d = draft(.domain, "github.com")
        d.name = "   "
        #expect(d.rule.name == nil)
        d.name = "Work"
        #expect(d.rule.name == "Work")
    }
}
