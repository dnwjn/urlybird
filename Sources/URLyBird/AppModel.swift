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
    @ObservationIgnored private var nameCache: [String: String] = [:]
    @ObservationIgnored private(set) lazy var picker = PickerController(model: self)
    @ObservationIgnored private(set) lazy var windows = WindowManager(model: self)
    @ObservationIgnored private(set) lazy var statusItem = StatusItemController(model: self)
    @ObservationIgnored private(set) lazy var updater = Updater()
    @ObservationIgnored private let hotkeys = HotkeyCenter()
    /// The palette shortcut that actually works right now; it can differ from
    /// the config when a new one was invalid or taken.
    private(set) var activeHotkey: Hotkey?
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
        _ = updater
        queue.release()
        drain()
    }

    // MARK: Palette hotkey

    /// The shortcut that worked before the recorder paused it; set while paused.
    @ObservationIgnored private var pausedHotkey: Hotkey?
    @ObservationIgnored private var hotkeyPaused = false

    /// Registers the palette hotkey, and again whenever the config changes it.
    private func registerHotkey() {
        _ = withObservationTracking {
            config.paletteHotkey
        } onChange: { [weak self] in
            Task { @MainActor in self?.registerHotkey() }
        }
        applyHotkey()
    }

    private func applyHotkey() {
        guard !hotkeyPaused else { return }
        let hotkey = config.paletteHotkey
        guard hotkey != activeHotkey else {
            hotkeyError = nil
            return
        }
        do {
            try hotkeys.register(hotkey) { [weak self] in self?.picker.showPalette() }
            activeHotkey = hotkey
            hotkeyError = nil
            logger.notice("palette hotkey registered: \(hotkey.modifiers.map(\.rawValue).joined(separator: "+"), privacy: .public)+\(hotkey.key, privacy: .public)")
        } catch {
            // The old shortcut, if any, is still registered.
            let reason = if case HotkeyError.invalid(let problem) = error { problem } else { "It may be in use by another app." }
            let kept = activeHotkey.map { " \($0.display) still works." } ?? ""
            hotkeyError = "Couldn't use \(hotkey.display) for the palette. \(reason)\(kept)"
            logger.error("hotkey: \(String(describing: error), privacy: .public)")
        }
    }

    /// While the shortcut recorder listens, the palette hotkey is switched off,
    /// so pressing the current one records it instead of opening the palette.
    /// On resume the config's shortcut is registered; if that fails, the one
    /// from before the pause comes back.
    func pausePaletteHotkey(_ paused: Bool) {
        guard paused != hotkeyPaused else { return }
        hotkeyPaused = paused
        if paused {
            pausedHotkey = activeHotkey
            hotkeys.unregister()
            activeHotkey = nil
            logger.notice("palette hotkey paused")
            return
        }
        logger.notice("palette hotkey resumed")
        let before = pausedHotkey
        pausedHotkey = nil
        applyHotkey()
        if activeHotkey == nil, let before, before != config.paletteHotkey,
           (try? hotkeys.register(before) { [weak self] in self?.picker.showPalette() }) != nil {
            activeHotkey = before
            hotkeyError = (hotkeyError ?? "") + " \(before.display) still works."
        }
    }

    func showPalette() {
        picker.showPalette()
    }

    func showMain() { windows.showMain() }
    func showSettings() { windows.showSettings() }

    /// Opens GitHub's bug form with the app and macOS versions filled in,
    /// routed like any clicked link (URLy Bird is usually the default browser).
    func reportBug() {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let url = BugReport.url(
            version: AppVersion(info: Bundle.main.infoDictionary ?? [:]),
            macOS: "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
        )
        handle(LinkRequest(url: url, mode: .click))
    }

    /// The link on the clipboard, if it holds one.
    func clipboardURL() -> URL? {
        NSPasteboard.general.string(forType: .string).flatMap(URLInput.typed)
    }

    /// The clipboard text, only when it holds a link: for prefilling fields
    /// without the user asking. On macOS 15.4+ the clipboard is first checked
    /// for a web link without reading it, so macOS's paste-permission prompt
    /// can only appear when there's a link to offer (and never when the user
    /// denied access). Explicit actions read the clipboard directly.
    func clipboardTextIfLink() async -> String? {
        let pasteboard = NSPasteboard.general
        if #available(macOS 15.4, *) {
            if pasteboard.accessBehavior == .alwaysDeny { return nil }
            let found = try? await pasteboard.detectedPatterns(for: [\.probableWebURL])
            guard found?.contains(\.probableWebURL) == true else { return nil }
        }
        return pasteboard.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// A full web link on the clipboard, for prefilling: unlike `clipboardURL`,
    /// a dotted word like `config.json` doesn't count.
    func clipboardLink() async -> URL? {
        await clipboardTextIfLink().flatMap(URLInput.webLink)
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
        migrateConfig()
    }

    /// Names the default profile in older Firefox/Zen targets (config version 2).
    /// Writes only when something changes.
    private func migrateConfig() {
        let defaults = Dictionary(
            discovered.filter(\.isDefaultProfile).compactMap { d in d.target.params["profile"].map { (d.target.app, $0) } },
            uniquingKeysWith: { first, _ in first }
        )
        guard ConfigMigration.nameDefaultProfiles(config, defaults: defaults) != config else { return }
        try? configStore.update { $0 = ConfigMigration.nameDefaultProfiles($0, defaults: defaults) }
        logger.notice("config migrated to version \(self.config.version)")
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
        // Host and source app are browsing data: private (shown as <private> unless debugging is enabled).
        logger.notice("link to \(refined.host ?? refined.scheme ?? "-", privacy: .private) from \(request.sourceApp ?? "-", privacy: .private) → \(Self.describe(decision), privacy: .public)")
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
        // A profile from another Mac opens in this Mac's default profile.
        let launch = catalog.first { $0.id == target.id }?.launchTarget ?? target
        guard let command = registry.launchCommand(for: url, target: launch, apps: apps, files: files) else {
            fail(request, refined: url, "That target isn't available on this Mac.")
            return
        }
        do {
            try await LaunchExecutor.run(command)
            // Target id only (app, profile, container, space), never the link itself; private,
            // because profile and container names say something about the user.
            logger.notice("open \(launch.app, privacy: .public) \(target.id, privacy: .private)")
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
    /// The name a target has when it isn't renamed.
    func defaultLabel(for target: Target) -> String {
        Catalog.defaultLabel(for: target, discovered: discovered)
    }

    func saveTargets(_ items: [CatalogItem]) {
        try? configStore.update { $0.targets = Catalog.entries(from: items, discovered: discovered) }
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

    /// An app icon at a fixed size, for menus (which ignore SwiftUI frames).
    func menuIcon(forApp bundleId: String?, size: CGFloat = 16) -> NSImage? {
        guard let icon = icon(forApp: bundleId)?.copy() as? NSImage else { return nil }
        icon.size = NSSize(width: size, height: size)
        return icon
    }

    /// The app's name as Finder shows it, or the bundle id if it isn't on this Mac.
    /// Cached like icons: views ask on every keystroke.
    func appName(forBundleId id: String) -> String {
        if let cached = nameCache[id] { return cached }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return id }
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        nameCache[id] = name
        return name
    }

    /// A target's label, or for one not in the catalog its default label
    /// (the app's name when known) with "(not on this Mac)".
    func targetLabel(_ id: String) -> String {
        if let item = catalog.first(where: { $0.id == id }) { return item.label }
        guard let target = Target(id: id) else { return "\(id) (not on this Mac)" }
        let label = defaultLabel(for: target)
        return "\(label == target.app ? appName(forBundleId: target.app) : label) (not on this Mac)"
    }
}
