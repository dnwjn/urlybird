import Foundation

/// "Report a Bug...": GitHub's bug form with the app and macOS versions
/// filled in (issue forms take a field's value from the query, by field id).
/// Nothing else is sent.
public enum BugReport {
    public static func url(version: AppVersion, macOS: String) -> URL {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "github.com"
        parts.path = "/dnwjn/urlybird/issues/new"
        parts.queryItems = [
            URLQueryItem(name: "template", value: "bug.yml"),
            URLQueryItem(name: "version", value: version.display),
            URLQueryItem(name: "macos", value: macOS),
        ]
        return parts.url!
    }
}
