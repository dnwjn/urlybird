import Foundation

/// A redirect wrapper whose real destination sits in a query parameter.
public struct UnwrapRule: Sendable {
    /// Host equals this or is a subdomain of it. A trailing `.*` matches any
    /// TLD (`google.*` matches `google.com`, `www.google.nl`, `google.co.uk`).
    public var hostSuffix: String
    public var pathPrefix: String?
    public var param: String

    public init(hostSuffix: String, pathPrefix: String? = nil, param: String) {
        self.hostSuffix = hostSuffix
        self.pathPrefix = pathPrefix
        self.param = param
    }

    func matches(host: String, path: String) -> Bool {
        if let pathPrefix, !path.hasPrefix(pathPrefix) { return false }
        let host = host.lowercased()
        if hostSuffix.hasSuffix(".*") {
            let base = String(hostSuffix.dropLast(2))
            let labels = host.split(separator: ".").map(String.init)
            guard let i = labels.lastIndex(of: base) else { return false }
            let tld = labels.count - i - 1
            return tld == 1 || tld == 2
        }
        return host == hostSuffix || host.hasSuffix("." + hostSuffix)
    }
}

/// Unwraps known redirect wrappers, offline.
public enum Unwrapper {
    public static let maxRounds = 5

    public static let builtIn: [UnwrapRule] = [
        UnwrapRule(hostSuffix: "safelinks.protection.outlook.com", param: "url"),
        UnwrapRule(hostSuffix: "google.*", pathPrefix: "/url", param: "q"),
        UnwrapRule(hostSuffix: "google.*", pathPrefix: "/url", param: "url"),
        UnwrapRule(hostSuffix: "linkedin.com", pathPrefix: "/redir/redirect", param: "url"),
        UnwrapRule(hostSuffix: "l.facebook.com", pathPrefix: "/l.php", param: "u"),
        UnwrapRule(hostSuffix: "l.instagram.com", param: "u"),
        UnwrapRule(hostSuffix: "youtube.com", pathPrefix: "/redirect", param: "q"),
        UnwrapRule(hostSuffix: "slack-redir.net", pathPrefix: "/link", param: "url"),
    ]

    public static func unwrap(_ url: URL, rules: [UnwrapRule] = builtIn) -> URL {
        var current = url
        for _ in 0..<maxRounds {
            guard let next = unwrapOnce(current, rules: rules) else { break }
            current = next
        }
        return current
    }

    private static func unwrapOnce(_ url: URL, rules: [UnwrapRule]) -> URL? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host else { return nil }
        let items = components.queryItems ?? []
        for rule in rules where rule.matches(host: host, path: components.path) {
            guard let value = items.first(where: { $0.name == rule.param })?.value,
                  let target = URLInput.parse(value),
                  let scheme = target.scheme?.lowercased(), scheme == "http" || scheme == "https",
                  target.host != nil
            else { continue }
            return target
        }
        return nil
    }
}

/// Strips tracking query parameters, keeping everything else byte-for-byte.
public enum Cleaner {
    public static let builtInParams: [String] = [
        "utm_*", "fbclid", "gclid", "dclid", "msclkid", "mc_eid", "mc_cid", "igshid", "_hsenc", "_hsmi", "ref_src",
    ]

    public static func clean(_ url: URL, extraParams: [String], exceptDomains: [String]) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.percentEncodedQueryItems, !items.isEmpty else { return url }
        if let host = components.host?.lowercased(),
           exceptDomains.contains(where: { host == $0.lowercased() || host.hasSuffix("." + $0.lowercased()) }) {
            return url
        }
        let patterns = (builtInParams + extraParams).map { $0.lowercased() }
        let kept = items.filter { item in !patterns.contains { matches(item.name.lowercased(), pattern: $0) } }
        guard kept.count != items.count else { return url }
        components.percentEncodedQueryItems = kept.isEmpty ? nil : kept
        return components.url ?? url
    }

    private static func matches(_ name: String, pattern: String) -> Bool {
        if pattern.hasSuffix("*") { return name.hasPrefix(pattern.dropLast()) }
        return name == pattern
    }
}

/// The refine pipeline: unwrap, then clean, each switchable.
public struct Refiner: Sendable {
    public var settings: RefineSettings

    public init(settings: RefineSettings) {
        self.settings = settings
    }

    public func refine(_ url: URL) -> URL {
        var result = url
        if settings.unwrap { result = Unwrapper.unwrap(result) }
        if settings.clean {
            result = Cleaner.clean(result, extraParams: settings.extraParams, exceptDomains: settings.exceptDomains)
        }
        return result
    }
}
