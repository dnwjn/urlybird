import Foundation
import Testing
@testable import URLyBirdCore

private func u(_ s: String) -> URL { URL(string: s)! }

private let calendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    return c
}()

/// 2026-12-21 is a Monday.
private func date(_ weekday: String, _ hour: Int, _ minute: Int = 0) -> Date {
    let day = ["Mon": 21, "Tue": 22, "Wed": 23, "Thu": 24, "Fri": 25, "Sat": 26, "Sun": 27][weekday]!
    return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func t(_ h: Int, _ m: Int = 0) -> ClockTime { ClockTime(hour: h, minute: m) }

@Suite struct RuleEngineTests {
    @Test func matcherKinds() {
        #expect(URLMatcher.host("github.com").matches(u("https://GitHub.com/x")))
        #expect(!URLMatcher.host("github.com").matches(u("https://api.github.com")))
        #expect(URLMatcher.domain("github.com").matches(u("https://GitHub.com/x")))
        #expect(URLMatcher.domain("github.com").matches(u("https://api.github.com")))
        #expect(!URLMatcher.domain("github.com").matches(u("https://notgithub.com")))
        #expect(URLMatcher.prefix("https://github.com/example").matches(u("https://github.com/example/repo")))
        #expect(URLMatcher.prefix("https://github.com/example").matches(u("HTTPS://GITHUB.COM/example/repo")))
        #expect(!URLMatcher.prefix("https://github.com/example").matches(u("https://github.com/other")))
        #expect(URLMatcher.regex("^https://.*\\.atlassian\\.net/").matches(u("https://example.atlassian.net/browse/X-1")))
        #expect(!URLMatcher.regex("(").matches(u("https://example.com/(")))
    }

    @Test func hostValueStripsURLParts() {
        let cases: [(String, String)] = [
            ("github.com", "github.com"),
            ("  GitHub.com ", "github.com"),
            ("https://github.com/example?tab=repos#x", "github.com"),
            ("http://github.com", "github.com"),
            ("github.com/example", "github.com"),
            ("https://user:pw@api.github.com:8443/x", "api.github.com"),
            ("github.com.", "github.com"),
            ("*.github.com", "github.com"),
        ]
        for (input, expected) in cases {
            #expect(URLMatcher.hostValue(input) == expected, "\(input)")
        }
    }

    @Test func handWrittenURLInDomainOrHostStillMatches() {
        #expect(URLMatcher.domain("https://github.com/example").matches(u("https://api.github.com/x")))
        #expect(URLMatcher.host("https://GitHub.com/").matches(u("https://github.com/x")))
        #expect(!URLMatcher.host("https://github.com/").matches(u("https://api.github.com/x")))
    }

    @Test func sourceAppCondition() {
        let rule = Rule(sourceApps: ["com.tinyspeck.slackmacgap"], target: "x")
        let url = u("https://example.com")
        #expect(RuleEngine.firstMatch(in: [rule], url: url, sourceApp: "com.tinyspeck.slackmacgap", date: date("Mon", 10), calendar: calendar) != nil)
        #expect(RuleEngine.firstMatch(in: [rule], url: url, sourceApp: "com.apple.Terminal", date: date("Mon", 10), calendar: calendar) == nil)
        #expect(RuleEngine.firstMatch(in: [rule], url: url, sourceApp: nil, date: date("Mon", 10), calendar: calendar) == nil)
    }

    @Test func timeWindowSameDay() {
        let c = TimeCondition(days: [1, 2, 3, 4, 5], from: t(9), to: t(17))
        #expect(c.contains(date("Wed", 9), calendar: calendar))
        #expect(c.contains(date("Wed", 16, 59), calendar: calendar))
        #expect(!c.contains(date("Wed", 17), calendar: calendar))
        #expect(!c.contains(date("Wed", 8, 59), calendar: calendar))
        #expect(!c.contains(date("Sat", 10), calendar: calendar))
    }

    @Test func timeWindowCrossesMidnight() {
        let c = TimeCondition(days: [5], from: t(22), to: t(2))
        #expect(c.contains(date("Fri", 23), calendar: calendar))
        #expect(c.contains(date("Sat", 1, 30), calendar: calendar))
        #expect(!c.contains(date("Sat", 23), calendar: calendar))
        #expect(!c.contains(date("Thu", 1), calendar: calendar))
        #expect(!c.contains(date("Fri", 1), calendar: calendar))
    }

    @Test func timeWholeDay() {
        let c = TimeCondition(days: [7], from: t(0), to: t(0))
        #expect(c.contains(date("Sun", 0), calendar: calendar))
        #expect(c.contains(date("Sun", 23, 59), calendar: calendar))
        #expect(!c.contains(date("Mon", 12), calendar: calendar))
    }

    @Test func allConditionsMustMatch() {
        let rule = Rule(
            sourceApps: ["com.tinyspeck.slackmacgap"],
            matcher: .domain("github.com"),
            time: TimeCondition(days: [1, 2, 3, 4, 5], from: t(9), to: t(17)),
            target: "x"
        )
        let slack = "com.tinyspeck.slackmacgap"
        func match(_ url: String, _ source: String?, _ d: Date) -> Bool {
            RuleEngine.firstMatch(in: [rule], url: u(url), sourceApp: source, date: d, calendar: calendar) != nil
        }
        #expect(match("https://github.com/a", slack, date("Tue", 10)))
        #expect(!match("https://gitlab.com/a", slack, date("Tue", 10)))
        #expect(!match("https://github.com/a", "com.apple.Mail", date("Tue", 10)))
        #expect(!match("https://github.com/a", slack, date("Sat", 10)))
    }

    @Test func firstMatchWinsAndSkipsDisabled() {
        let a = Rule(name: "a", matcher: .domain("example.com"), target: "a")
        let b = Rule(name: "b", matcher: .host("example.com"), target: "b")
        let url = u("https://example.com")
        #expect(RuleEngine.firstMatch(in: [a, b], url: url, sourceApp: nil, date: date("Mon", 10), calendar: calendar)?.name == "a")
        var disabled = a
        disabled.enabled = false
        #expect(RuleEngine.firstMatch(in: [disabled, b], url: url, sourceApp: nil, date: date("Mon", 10), calendar: calendar)?.name == "b")
    }

    @Test func ruleWithoutConditionsNeverMatches() {
        let empty = Rule(target: "x")
        #expect(RuleEngine.firstMatch(in: [empty], url: u("https://example.com"), sourceApp: "a", date: date("Mon", 10), calendar: calendar) == nil)
    }

    @Test func alwaysRuleStripsWWW() {
        let target = Target(app: "com.apple.Safari")
        let rule = Rule.always(host: "www.example.com", target: target)
        #expect(rule.matcher == .domain("example.com"))
        #expect(rule.target == "com.apple.Safari")
        #expect(rule.name == "Always www.example.com")
    }
}
