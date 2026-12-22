import Foundation

public enum LinkMode: Sendable {
    /// A link clicked in another app.
    case click
    /// Typed or pasted into the command palette.
    case palette
    /// Reopened from recent links.
    case reopen
}

public struct LinkRequest: Equatable, Sendable {
    public var url: URL
    public var sourceApp: String?
    public var date: Date
    public var mode: LinkMode
    /// ⌥ held while clicking: always show the picker.
    public var forcePicker: Bool

    public init(url: URL, sourceApp: String? = nil, date: Date = Date(), mode: LinkMode = .click, forcePicker: Bool = false) {
        self.url = url
        self.sourceApp = sourceApp
        self.date = date
        self.mode = mode
        self.forcePicker = forcePicker
    }
}

public enum Decision: Equatable, Sendable {
    case open(Target)
    case pick(preselected: Target?)
}

public enum Router {
    /// Refine the link, then either open it via the first matching rule or
    /// show the picker. Only a click with an available rule target auto-opens.
    public static func decide(
        _ request: LinkRequest,
        config: Config,
        catalog: [CatalogItem],
        calendar: Calendar = .current
    ) -> (refined: URL, decision: Decision) {
        let refined = Refiner(settings: config.refine).refine(request.url)
        let rule = RuleEngine.firstMatch(
            in: config.rules, url: refined, sourceApp: request.sourceApp, date: request.date, calendar: calendar
        )
        let target = rule.flatMap { rule in catalog.first { $0.id == rule.target && $0.available }?.target }
        guard let target else { return (refined, .pick(preselected: nil)) }
        if request.mode == .click && !request.forcePicker { return (refined, .open(target)) }
        return (refined, .pick(preselected: target))
    }
}
