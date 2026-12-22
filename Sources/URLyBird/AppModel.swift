import AppKit
import Observation
import SwiftUI
import os
import URLyBirdBrowsers
import URLyBirdCore
import URLyBirdPlatform

/// Wires the layers together: links come in, get routed, and either open
/// directly or go through the picker.
@MainActor @Observable
final class AppModel {
    let configStore = ConfigStore()
    let historyStore = HistoryStore()
    @ObservationIgnored let registry = BrowserRegistry()
    @ObservationIgnored let files = DiskFileReader()
    @ObservationIgnored private let logger = Logger(subsystem: "dev.urlybird.URLyBird", category: "router")
    @ObservationIgnored private var intake: URLIntake?
    /// Held until `start()` has scanned the browsers, so a link that launched
    /// the app gets a full picker.
    @ObservationIgnored private var queue = LinkQueue(held: true)
    /// A link or file came in (used to decide whether launch shows the window).
    @ObservationIgnored private(set) var receivedLink = false
    @ObservationIgnored private var iconCache: [String: NSImage] = [:]
    @ObservationIgnored private(set) lazy var picker = PickerController(model: self)
    @ObservationIgnored private(set) lazy var windows = WindowManager(model: self)
    @ObservationIgnored private(set) lazy var statusItem = StatusItemController(model: self)
    @ObservationIgnored private let hotkeys = HotkeyCenter()
    @ObservationIgnored private var registeredHotkey: Hotkey?
    private(set) var hotkeyError: String?

    private(set) var apps: [InstalledApp] = []
    private(set) var discovered: [DiscoveredTarget] = []

    var config: Config { configStore.config }

    /// Config entries merged with what's on this Mac.
    var catalog: [CatalogItem] { Catalog.merge(entries: config.targets, discovered: discovered) }

    func installIntake() {
        let intake = URLIntake { [weak self] request in self?.handle(request) }
        intake.install()
        self.intake = intake
    }

    func start() {
        rescan()
        registerHotkey()
        historyStore.trim(to: config.historyLimit)
        statusItem.start()
        queue.release()
        drain()
    }

    // MARK: Palette hotkey

    /// Registers the palette hotkey, and again whenever the config changes it.
    private func registerHotkey() {
        let hotkey = withObservationTracking {
            config.paletteHotkey
        } onChange: { [weak self] in
            Task { @MainActor in self?.registerHotkey() }
        }
        guard hotkey != registeredHotkey else { return }
        do {
            try hotkeys.register(hotkey) { [weak self] in self?.picker.showPalette() }
            registeredHotkey = hotkey
            hotkeyError = nil
            logger.notice("palette hotkey registered: \(hotkey.modifiers.map(\.rawValue).joined(separator: "+"), privacy: .public)+\(hotkey.key, privacy: .public)")
        } catch {
            registeredHotkey = nil
            hotkeyError = "Couldn't register the palette shortcut (it may be in use)."
            logger.error("hotkey: \(String(describing: error), privacy: .public)")
        }
    }

    func showPalette() {
        picker.showPalette()
    }

    func showMain() { windows.showMain() }
    func showSettings() { windows.showSettings() }

    /// The link on the clipboard, if it holds one.
    func clipboardURL() -> URL? {
        NSPasteboard.general.string(forType: .string).flatMap(URLInput.typed)
    }

    /// Quick action: show the picker for the link on the clipboard.
    func openClipboardLink() {
        guard let url = clipboardURL() else { return NSSound.beep() }
        handle(LinkRequest(url: url, mode: .palette))
    }

    /// Quick action: replace the clipboard link with its cleaned version.
    func cleanClipboardLink() {
        guard let url = clipboardURL() else { return NSSound.beep() }
        let refined = Refiner(settings: config.refine).refine(url)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(refined.absoluteString, forType: .string)
    }

    /// Recent links: show the picker again for an earlier link.
    func reopen(_ entry: HistoryEntry) {
        handle(LinkRequest(url: entry.refined, sourceApp: entry.sourceApp, mode: .reopen))
    }

    func rescan() {
        apps = AppLocator.all(extraBundleIds: NativeAppAdapter.bundleIds)
        discovered = registry.discover(apps: apps, files: files)
        logger.notice("discovered \(self.discovered.count) targets")
    }

    // MARK: Routing

    func handle(_ request: LinkRequest) {
        guard URLInput.isRoutable(request.url) else {
            logger.notice("ignored link with scheme \(request.url.scheme ?? "-", privacy: .public)")
            return
        }
        receivedLink = true
        guard queue.push(request) else { return }
        drain()
    }

    /// Process queued links until one needs the picker. Everything that wants
    /// the picker goes through the queue, so a link on screen is never replaced.
    func drain() {
        while !picker.isShowing, let next = queue.pop() {
            switch next {
            case .new(let request):
                process(request)
            case .retry(let request, let refined, let error):
                let decision = Router.decide(request, config: config, catalog: catalog).decision
                var preselected: Target?
                if case .pick(let p) = decision { preselected = p }
                if case .open(let t) = decision, error == nil { preselected = t }
                picker.show(request: request, refined: refined, preselected: preselected, error: error)
            }
        }
    }

    /// Put a link back at the front, e.g. when the palette pre-empts the picker.
    func requeue(_ request: LinkRequest, refined: URL, error: String? = nil) {
        queue.requeue(request, refined: refined, error: error)
    }

    private func process(_ request: LinkRequest) {
        let (refined, decision) = Router.decide(request, config: config, catalog: catalog)
        // Host only: full links can carry tokens and must not land in the system log.
        logger.notice("link to \(refined.host ?? refined.scheme ?? "-", privacy: .public) from \(request.sourceApp ?? "-", privacy: .public) → \(Self.describe(decision), privacy: .public)")
        switch decision {
        case .open(let target):
            Task { await open(target, url: refined, request: request) }
        case .pick(let preselected):
            picker.show(request: request, refined: refined, preselected: preselected)
        }
    }

    private static func describe(_ decision: Decision) -> String {
        switch decision {
        case .open(let t): "open \(t.app)"
        case .pick(let p): p == nil ? "picker" : "picker (preselected \(p!.app))"
        }
    }

    func open(_ target: Target, url: URL, request: LinkRequest) async {
        guard let command = registry.launchCommand(for: url, target: target, apps: apps, files: files) else {
            fail(request, refined: url, "That target isn't available on this Mac.")
            return
        }
        do {
            try await LaunchExecutor.run(command)
            // Target id only (app, profile, container, space): never the link itself.
            logger.notice("open \(target.id, privacy: .public)")
            historyStore.add(
                HistoryEntry(date: request.date, sourceApp: request.sourceApp, original: request.url, refined: url, target: target.id),
                limit: config.historyLimit
            )
        } catch {
            logger.error("launch failed: \(error.localizedDescription, privacy: .public)")
            fail(request, refined: url, "Couldn't open it: \(error.localizedDescription)")
        }
    }

    /// A link that couldn't be opened goes back to the front of the queue with
    /// its error, so it never replaces another link that's on screen.
    private func fail(_ request: LinkRequest, refined: URL, _ message: String) {
        queue.requeue(request, refined: refined, error: message)
        drain()
    }

    /// "Always open <host> here": add a rule at the top, then open.
    func alwaysOpen(_ target: Target, url: URL, request: LinkRequest) async {
        if let host = url.host {
            try? configStore.update { $0.rules.insert(Rule.always(host: host, target: target), at: 0) }
        }
        await open(target, url: url, request: request)
    }

    // MARK: Settings helpers

    /// A binding into the config that saves on every change.
    func binding<Value>(_ keyPath: WritableKeyPath<Config, Value>) -> Binding<Value> {
        Binding(
            get: { self.config[keyPath: keyPath] },
            set: { value in try? self.configStore.update { $0[keyPath: keyPath] = value } }
        )
    }

    /// Persist the full target list (order, labels, visibility, shortcuts).
    /// A label equal to the discovered default is stored as nil, so it follows renames.
    func saveTargets(_ items: [CatalogItem]) {
        let defaults = Dictionary(discovered.map { ($0.target.id, $0.label) }, uniquingKeysWith: { a, _ in a })
        let entries = items.map { item in
            TargetEntry(
                target: item.target,
                label: item.label == defaults[item.id] ? nil : item.label,
                hidden: item.hidden,
                hotkey: item.hotkey?.isEmpty == true ? nil : item.hotkey
            )
        }
        try? configStore.update { $0.targets = entries }
    }

    func saveRules(_ rules: [Rule]) {
        try? configStore.update { $0.rules = rules }
    }

    // MARK: Icons

    func icon(forApp bundleId: String?) -> NSImage? {
        guard let bundleId else { return nil }
        if let cached = iconCache[bundleId] { return cached }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else { return nil }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        iconCache[bundleId] = image
        return image
    }
}
