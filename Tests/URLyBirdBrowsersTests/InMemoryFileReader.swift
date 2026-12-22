import Foundation
import URLyBirdBrowsers

/// Test double for `FileReader`: files keyed by absolute path.
struct InMemoryFileReader: FileReader {
    let home: URL
    var files: [String: Data]

    init(home: URL = URL(fileURLWithPath: "/Users/test"), files: [String: Data] = [:]) {
        self.home = home
        self.files = files
    }

    func read(_ url: URL) -> Data? { files[url.standardizedFileURL.path] }

    /// Place a file at `~/Library/Application Support/<relative>`.
    mutating func put(appSupport relative: String, _ data: Data) {
        files[appSupport(relative).standardizedFileURL.path] = data
    }
}

enum Fixture {
    static func data(_ name: String) -> Data {
        let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")!
        return try! Data(contentsOf: url)
    }

    static func string(_ name: String) -> String { String(decoding: data(name), as: UTF8.self) }
}

func app(_ bundleId: String, _ name: String) -> InstalledApp {
    InstalledApp(
        bundleId: bundleId,
        name: name,
        bundleURL: URL(fileURLWithPath: "/Applications/\(name).app"),
        executableURL: URL(fileURLWithPath: "/Applications/\(name).app/Contents/MacOS/\(name.lowercased())")
    )
}
