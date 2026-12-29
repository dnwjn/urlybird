import AppKit
import os
import SwiftUI
import URLyBirdCore

/// Shows the picker/palette panel and turns key presses into actions.
@MainActor
final class PickerController {
    private unowned let app: AppModel
    let state = PickerModel()
    private var panel: PickerPanel?
    private var keyMonitor: Any?
    /// The app that was frontmost before the palette activated us; refocused on cancel.
    private var previousApp: NSRunningApplication?
    private let logger = Logger(subsystem: "dev.urlybird.URLyBird", category: "picker")

    init(model: AppModel) {
        self.app = model
    }

    var isShowing: Bool { panel?.isVisible == true }

    // MARK: Showing

    /// Picker mode: a link that needs a choice. Appears at the cursor.
    func show(request: LinkRequest, refined: URL, preselected: Target?, error: String? = nil) {
        state.mode = .picker
        state.request = request
        state.refined = refined
        state.text = refined.absoluteString
        state.error = error
        state.historyResults = []
        state.sourceIcon = app.icon(forApp: request.sourceApp)
        state.setItems(visibleItems(), preselected: preselected)
        previousApp = Self.frontmostOtherApp()
        present(at: NSEvent.mouseLocation, centered: false)
    }

    /// Palette mode: type or paste a link, or search recent links.
    func showPalette() {
        if isShowing {
            if state.mode == .picker, let refined = state.refined {
                app.requeue(state.request, refined: refined, error: state.error)
            }
            close(refocus: false, drain: false)
        }
        state.mode = .palette
        state.error = nil
        state.sourceIcon = nil
        state.text = ""
        textChanged()
        previousApp = Self.frontmostOtherApp()
        present(at: .zero, centered: true)
        Task { @MainActor [weak self] in
            // A link on the clipboard fills the field, unless the user started typing.
            guard let self, let text = await self.app.clipboardTextIfLink(), URLInput.typed(text) != nil,
                  self.isShowing, self.state.mode == .palette, self.state.text.isEmpty else { return }
            self.state.text = text
            self.textChanged()
            // Show the cleaned link, so what's in the field is what opens.
            if let refined = self.state.refined { self.state.text = refined.absoluteString }
        }
    }

    func visibleItems() -> [CatalogItem] {
        app.catalog.filter { !$0.hidden && $0.available }
    }

    /// Palette: re-evaluate the text field.
    func textChanged() {
        guard state.mode == .palette else { return }
        if let url = URLInput.typed(state.text) {
            let request = LinkRequest(url: url, mode: .palette)
            let (refined, decision) = Router.decide(request, config: app.config, catalog: app.catalog)
            state.request = request
            state.refined = refined
            var preselected: Target?
            if case .pick(let p) = decision { preselected = p }
            state.setItems(visibleItems(), preselected: preselected)
        } else {
            state.refined = nil
            state.historyResults = app.historyStore.history.search(state.text, max: 8)
            state.selection = 0
        }
    }

    // MARK: Actions

    func perform(_ action: PickerAction) {
        switch action {
        case .open(let index): open(index, always: false)
        case .alwaysOpen(let index): open(index, always: true)
        case .confirm:
            if state.showsHistory { pickHistory(state.selection) } else { open(state.selection, always: false) }
        case .moveUp: state.move(-1)
        case .moveDown: state.move(1)
        case .cancel: close(refocus: true)
        case .copy:
            if let url = state.refined {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(url.absoluteString, forType: .string)
            }
            close(refocus: true)
        }
    }

    /// Palette: put a recent link in the field, so its targets show.
    func pickHistory(_ index: Int) {
        guard state.historyResults.indices.contains(index) else { return }
        state.text = state.historyResults[index].refined.absoluteString
        textChanged()
    }

    func open(_ index: Int, always: Bool) {
        guard !state.showsHistory, state.items.indices.contains(index), let url = state.refined else { return }
        let target = state.items[index].target
        let request = state.request
        close(refocus: false) // the target app activates itself
        Task {
            if always { await app.alwaysOpen(target, url: url, request: request) }
            else { await app.open(target, url: url, request: request) }
        }
    }

    func close(refocus: Bool = true, drain: Bool = true) {
        if isShowing { logger.notice("closed") }
        removeKeyMonitor()
        panel?.onResignKey = nil
        panel?.orderOut(nil)
        if refocus, let previousApp, previousApp != NSRunningApplication.current {
            previousApp.activate()
        }
        previousApp = nil
        if drain { app.drain() }
    }

    // MARK: Panel

    private func present(at point: NSPoint, centered: Bool) {
        // A fresh panel every time: with a reused panel and a new hosting view,
        // SwiftUI's `.focused` stopped working after the first open, so the
        // palette field didn't get the cursor.
        let panel = PickerPanel()
        self.panel = panel
        let hosting = NSHostingView(rootView: PickerView(state: state, controller: self))
        panel.contentView = hosting
        panel.setContentSize(hosting.fittingSize)
        if centered { center(panel) } else { position(panel, at: point) }
        installKeyMonitor()
        if centered { NSApp.activate() } // the text field needs real focus
        panel.makeKeyAndOrderFront(nil)
        if !panel.isKeyWindow {
            // A non-activating panel doesn't always get keyboard focus while
            // another app is active; activate so the shortcuts work. Cancel
            // hands focus back to `previousApp`.
            NSApp.activate()
            panel.makeKeyAndOrderFront(nil)
        }
        panel.onResignKey = { [weak self] in self?.close(refocus: false) }
        // Focus arrives later (after NSApp.activate()); PickerPanel logs "focused" then.
        logger.notice("shown mode=\(String(describing: self.state.mode), privacy: .public)")
    }

    private func position(_ panel: NSPanel, at point: NSPoint) {
        let screen = NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero
        var origin = NSPoint(x: point.x, y: point.y - panel.frame.height)
        origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - panel.frame.width - 8)
        origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - panel.frame.height - 8)
        panel.setFrameOrigin(origin)
    }

    /// Horizontally centered, top edge a third of the way down the screen.
    private func center(_ panel: NSPanel) {
        let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let top = visible.maxY - visible.height / 3
        panel.setFrameOrigin(NSPoint(x: visible.midX - panel.frame.width / 2, y: top - panel.frame.height))
    }

    // MARK: Keys

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isShowing, event.window === self.panel else { return event }
            guard let key = Self.pickerKey(event) else { return event }
            let modifiers = Self.modifiers(event.modifierFlags)
            guard let action = PickerInput.action(for: key, modifiers: modifiers, mode: self.state.mode, shortcuts: self.state.shortcuts)
            else { return event }
            self.perform(action)
            return nil
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    static func pickerKey(_ event: NSEvent) -> PickerKey? {
        switch event.keyCode {
        case 126: return .up
        case 125: return .down
        case 36, 76: return .enter
        case 53: return .escape
        default:
            // The digit row by position, so it picks by number on every layout.
            if let digit = PickerInput.digit(forKeyCode: event.keyCode) { return .character(digit) }
            // Base character without Shift, so ⇧2 reads as "2", not "@".
            guard let c = event.characters(byApplyingModifiers: []), !c.isEmpty else { return nil }
            return .character(c)
        }
    }

    static func modifiers(_ flags: NSEvent.ModifierFlags) -> Set<Modifier> { Modifier.set(from: flags) }

    func icon(for item: CatalogItem) -> NSImage? { app.icon(forApp: item.target.app) }

    private static func frontmostOtherApp() -> NSRunningApplication? {
        let front = NSWorkspace.shared.frontmostApplication
        return front == NSRunningApplication.current ? nil : front
    }
}
