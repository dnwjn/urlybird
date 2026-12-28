import Foundation
import Testing
@testable import URLyBirdCore

@Suite struct RuleDescriptionTests {
    private func time(_ from: (Int, Int), _ to: (Int, Int), days: Set<Int> = [1, 2, 3, 4, 5]) -> TimeCondition {
        TimeCondition(days: days, from: ClockTime(hour: from.0, minute: from.1), to: ClockTime(hour: to.0, minute: to.1))
    }

    @Test func dayText() {
        #expect(RuleDescription.days([1, 2, 3, 4, 5]) == "weekdays")
        #expect(RuleDescription.days([6, 7]) == "weekend")
        #expect(RuleDescription.days(Set(1...7)) == "every day")
        #expect(RuleDescription.days([1, 3]) == "Mon, Wed")
        #expect(RuleDescription.days([]) == "no days")
    }

    @Test func timeText() {
        let work = time((9, 0), (17, 0))
        #expect(RuleDescription.timeRange(work) == "9:00-17:00")
        #expect(RuleDescription.compactTimeRange(work) == "9-17")
        #expect(RuleDescription.timeHint(work) == nil)
        #expect(RuleDescription.compactTimeRange(time((9, 30), (17, 0))) == "9:30-17")
        #expect(RuleDescription.timeHint(time((22, 0), (2, 0))) == "until 02:00 the next day")
        let allDay = time((8, 0), (8, 0))
        #expect(RuleDescription.timeHint(allDay) == "all day")
        #expect(RuleDescription.timeRange(allDay) == "")
    }

    @Test func linkText() {
        #expect(RuleDescription.link(.domain("github.com")) == "github.com")
        #expect(RuleDescription.link(.host("github.com")) == "only github.com")
        #expect(RuleDescription.link(.prefix("https://x.com/a")) == "starts with https://x.com/a")
        #expect(RuleDescription.link(.regex("^a")) == "matches ^a")
        #expect(RuleDescription.link(nil) == "any link")
    }

    @Test func summaryAndBadges() {
        let label: (String) -> String = { _ in "Zen · Work" }
        let names: (String) -> String = { ["s": "Slack", "m": "Mail"][$0] ?? $0 }
        #expect(RuleDescription.summary(Rule(matcher: .domain("github.com"), target: "t"), targetLabel: label) == "github.com → Zen · Work")
        #expect(RuleDescription.summary(Rule(sourceApps: ["s"], target: "t"), targetLabel: label) == "Any link → Zen · Work")

        let full = Rule(sourceApps: ["s", "m"], matcher: .domain("github.com"), time: time((9, 0), (17, 0)), target: "t")
        #expect(RuleDescription.badges(full, appName: names) == ["from Slack, Mail", "weekdays 9-17"])
        #expect(RuleDescription.conditions(full, appName: names) == "from Slack, Mail · weekdays 9:00-17:00")

        let allDay = Rule(matcher: .domain("x.com"), time: time((0, 0), (0, 0)), target: "t")
        #expect(RuleDescription.badges(allDay, appName: names) == ["weekdays"])

        let plain = Rule(matcher: .domain("x.com"), target: "t")
        #expect(RuleDescription.badges(plain, appName: names) == [])
        #expect(RuleDescription.conditions(plain, appName: names) == "")
    }

    @Test func exampleChips() {
        let text = { (m: URLMatcher?) in RuleDescription.examples(m).map { "\($0.host)=\($0.matches)" } }
        #expect(text(.domain("github.com")) == ["github.com=true", "docs.github.com=true", "notgithub.com=false"])
        #expect(text(.host("github.com")) == ["github.com=true", "docs.github.com=false"])
        #expect(text(.domain("")) == [])
        #expect(text(.prefix("https://x.com")) == [])
        #expect(text(.regex("(")) == [])
        #expect(text(nil) == [])
    }
}
