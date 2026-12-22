import Foundation
import URLyBirdBrowsers

/// Real file access for browser discovery (read-only).
public struct DiskFileReader: FileReader {
    public let home: URL

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.home = home
    }

    public func read(_ url: URL) -> Data? {
        try? Data(contentsOf: url, options: .mappedIfSafe)
    }
}
