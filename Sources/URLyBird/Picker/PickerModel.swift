import AppKit
import Observation
import URLyBirdCore

/// State of one picker or palette session.
@MainActor @Observable
final class PickerModel {
    var mode: PickerMode = .picker
    var request = LinkRequest(url: URL(string: "about:blank")!)
    var refined: URL?
    /// The palette's text field.
    var text = ""
    /// Bumped each time the panel becomes key, so the field (re)takes focus:
    /// opened from the menu bar, the panel only becomes key after the menu closes.
    var focusRequests = 0
    var items: [CatalogItem] = []
    var shortcuts: [String?] = []
    var selection = 0
    var preselected: Target?
    var error: String?
    var sourceIcon: NSImage?
    /// Palette: recent links matching `text` while it isn't a URL.
    var historyResults: [HistoryEntry] = []

    var showsHistory: Bool { mode == .palette && refined == nil }

    var rowCount: Int { showsHistory ? historyResults.count : items.count }

    func setItems(_ items: [CatalogItem], preselected: Target?) {
        self.items = items
        self.preselected = preselected
        shortcuts = PickerShortcuts.assign(items.map(\.hotkey))
        selection = preselected.flatMap { p in items.firstIndex { $0.target == p } } ?? 0
    }

    func move(_ delta: Int) {
        guard rowCount > 0 else { return }
        selection = min(max(selection + delta, 0), rowCount - 1)
    }

    var displayURL: String {
        guard let refined else { return text }
        var s = refined.absoluteString
        for prefix in ["https://", "http://"] where s.hasPrefix(prefix) { s.removeFirst(prefix.count) }
        return s
    }
}
