import Foundation
import Observation
import os
import URLyBirdCore

public enum ConfigStoreError: Error, LocalizedError {
    case fileInvalid(String)

    public var errorDescription: String? {
        switch self {
        case .fileInvalid(let reason): "Fix config.json first: \(reason)"
        }
    }
}

/// Loads, saves and watches `~/.config/urlybird/config.json`, which the user owns.
///
/// Both the directory (atomic replaces by editors and chezmoi) and the file
/// itself (in-place saves) are watched. An invalid file keeps the last good
/// config in memory, and the app never writes over a file it couldn't read.
@MainActor @Observable
public final class ConfigStore {
    public static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".config/urlybird/config.json")
    }

    public let fileURL: URL
    public private(set) var config: Config
    public private(set) var loadError: String?

    @ObservationIgnored private let logger = Logger(subsystem: "dev.urlybird.URLyBird", category: "config")
    /// Bytes of the last file that decoded (or that we wrote).
    @ObservationIgnored private var lastData: Data?
    @ObservationIgnored private var source: (any DispatchSourceFileSystemObject)?
    @ObservationIgnored private var fileSource: (any DispatchSourceFileSystemObject)?
    @ObservationIgnored private var pendingReload: Task<Void, Never>?

    public init(fileURL: URL = ConfigStore.defaultURL, watch: Bool = true) {
        self.fileURL = fileURL
        self.config = Config()
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: fileURL.path) {
            reload()
        } else {
            try? write(Config())
        }
        if watch {
            startWatching(dir)
            watchFile()
        }
    }

    isolated deinit {
        source?.cancel()
        fileSource?.cancel()
    }

    /// Applies a change on top of what's on disk right now. Refused while the
    /// file can't be read, so the user's file is never replaced by defaults.
    public func update(_ mutate: (inout Config) -> Void) throws {
        reload()
        if let loadError { throw ConfigStoreError.fileInvalid(loadError) }
        var next = config
        mutate(&next)
        // Nothing changed (e.g. Settings echoing an external edit): leave the file alone.
        guard next != config else { return }
        try write(next)
    }

    public func reload() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        guard data != lastData else {
            loadError = nil // back to the last good bytes
            return
        }
        do {
            config = try ConfigCodec.decode(data)
            lastData = data
            loadError = nil
            logger.notice("config loaded (\(self.config.rules.count) rules)")
        } catch {
            loadError = "config.json is invalid: \(Self.describe(error))"
            logger.error("config invalid, keeping last good: \(self.loadError ?? "", privacy: .public)")
        }
    }

    private func write(_ next: Config) throws {
        let data = try ConfigCodec.encode(next)
        try data.write(to: fileURL, options: .atomic)
        lastData = data
        config = next
        loadError = nil
    }

    private func startWatching(_ dir: URL) {
        let fd = open(dir.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.scheduleReload() }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        self.source = source
    }

    /// Watches the file's own vnode for in-place saves. Re-armed after every
    /// event, because an atomic replace or delete leaves the old vnode behind.
    private func watchFile() {
        fileSource?.cancel()
        fileSource = nil
        let fd = open(fileURL.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd, eventMask: [.write, .extend, .delete, .rename, .attrib], queue: .main
        )
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.scheduleReload() }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        fileSource = source
    }

    private func scheduleReload() {
        pendingReload?.cancel()
        pendingReload = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled, let self else { return }
            self.reload()
            if self.source != nil { self.watchFile() }
        }
    }

    private static func describe(_ error: any Error) -> String {
        switch error {
        case DecodingError.dataCorrupted(let c), DecodingError.typeMismatch(_, let c), DecodingError.valueNotFound(_, let c):
            let path = c.codingPath.map(\.stringValue).joined(separator: ".")
            return path.isEmpty ? c.debugDescription : "\(path): \(c.debugDescription)"
        case DecodingError.keyNotFound(let key, _):
            return "missing \(key.stringValue)"
        default:
            return error.localizedDescription
        }
    }
}
