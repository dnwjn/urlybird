import Foundation

public enum URLInput {
    /// What the user typed into the palette. Bare hosts get `https://`.
    public static func typed(_ text: String) -> URL? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        let lower = s.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            guard let url = parse(s), url.host?.isEmpty == false else { return nil }
            return url
        }
        if s.contains("://") { return nil }
        let host = String(lower.prefix { $0 != "/" && $0 != "?" && $0 != "#" })
        let hostOnly = String(host.prefix { $0 != ":" })
        let isLocal = hostOnly == "localhost"
        let looksLikeDomain = hostOnly.contains(".") && !hostOnly.hasPrefix(".") && !hostOnly.hasSuffix(".")
        guard isLocal || looksLikeDomain else { return nil }
        guard let url = parse("https://" + s), url.host?.isEmpty == false else { return nil }
        return url
    }

    /// A full web link (with `http://` or `https://`), as on the clipboard.
    /// Unlike `typed`, a bare word like `config.json` isn't taken for a host.
    public static func webLink(_ text: String) -> URL? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard s.hasPrefix("http://") || s.hasPrefix("https://") else { return nil }
        return typed(text)
    }

    /// A URL string handed over by another app.
    public static func incoming(_ string: String) -> URL? {
        guard let url = parse(string.trimmingCharacters(in: .whitespacesAndNewlines)), url.scheme != nil else { return nil }
        return url
    }

    /// Only web links (with a host) and local files are routed.
    public static func isRoutable(_ url: URL) -> Bool {
        switch url.scheme?.lowercased() {
        case "http", "https": url.host?.isEmpty == false
        case "file": true
        default: false
        }
    }

    /// Parses a URL string, percent-encoding only the characters that need it
    /// and keeping existing `%XX` escapes as they are.
    static func parse(_ s: String) -> URL? {
        if let url = URL(string: s, encodingInvalidCharacters: false) { return url }
        var allowed = CharacterSet.urlQueryAllowed
        allowed.formUnion(.urlPathAllowed)
        allowed.insert(charactersIn: "#%")
        if let encoded = s.addingPercentEncoding(withAllowedCharacters: allowed),
           let url = URL(string: encoded, encodingInvalidCharacters: false) {
            return url
        }
        return URL(string: s)
    }
}
