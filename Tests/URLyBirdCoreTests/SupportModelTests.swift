import Foundation
import Testing
@testable import URLyBirdCore

private func u(_ s: String) -> URL { URL(string: s)! }

private func entry(_ url: String, at seconds: TimeInterval) -> HistoryEntry {
    HistoryEntry(date: Date(timeIntervalSince1970: seconds), sourceApp: nil, original: u(url), refined: u(url), target: nil)
}

@Suite struct SupportModelTests {
    @Test func historyNewestFirstAndCapped() {
        var h = History()
        h.add(entry("https://a.com", at: 1), limit: 2)
        h.add(entry("https://b.com", at: 2), limit: 2)
        h.add(entry("https://c.com", at: 3), limit: 2)
        #expect(h.entries.map(\.refined.host) == ["c.com", "b.com"])
        #expect(h.recent(1).map(\.refined.host) == ["c.com"])
        h.clear()
        #expect(h.entries.isEmpty)
    }

    @Test func historyLimitZeroStoresNothing() {
        var h = History()
        h.add(entry("https://a.com", at: 1), limit: 0)
        #expect(h.entries.isEmpty)
    }

    @Test func historySearch() {
        var h = History()
        h.add(entry("https://github.com/example", at: 1), limit: 10)
        h.add(entry("https://example.com", at: 2), limit: 10)
        h.add(entry("https://github.com/example", at: 3), limit: 10)
        let hits = h.search("GITHU")
        #expect(hits.count == 1)
        #expect(hits[0].date == Date(timeIntervalSince1970: 3))
        #expect(h.search("nothing").isEmpty)
    }

    @Test func queueDropsQuickDuplicates() {
        var q = LinkQueue()
        let t0 = Date(timeIntervalSince1970: 100)
        let a = LinkRequest(url: u("https://a.com"), sourceApp: "s", date: t0)
        let pushes = [
            q.push(a),
            q.push(LinkRequest(url: u("https://a.com"), sourceApp: "s", date: t0.addingTimeInterval(0.5))),
            q.push(LinkRequest(url: u("https://a.com"), sourceApp: "s", date: t0.addingTimeInterval(1.5))),
            q.push(LinkRequest(url: u("https://a.com"), sourceApp: "other", date: t0.addingTimeInterval(1.6))),
            q.push(LinkRequest(url: u("https://b.com"), sourceApp: "other", date: t0.addingTimeInterval(1.7))),
        ]
        #expect(pushes == [true, false, true, true, true])
        let popped = [q.pop(), q.pop(), q.pop(), q.pop(), q.pop()]
        #expect(popped[0]?.request.date == t0)
        #expect(popped[1]?.request.date == t0.addingTimeInterval(1.5))
        #expect(popped[2]?.request.sourceApp == "other")
        #expect(popped[3]?.request.url.host == "b.com")
        #expect(popped[4] == nil)
        #expect(q.isEmpty)
    }

    /// Final review I3/I4: a link that was on screen (or failed to open) goes back first.
    @Test func requeueGoesFirstAndKeepsError() {
        var q = LinkQueue()
        let a = LinkRequest(url: u("https://a.com"), date: Date(timeIntervalSince1970: 1))
        let b = LinkRequest(url: u("https://b.com"), date: Date(timeIntervalSince1970: 2))
        _ = q.push(b)
        q.requeue(a, refined: u("https://a.com/clean"), error: "boom")
        #expect(q.pop() == .retry(a, refined: u("https://a.com/clean"), error: "boom"))
        #expect(q.pop() == .new(b))
        // A requeued link is not swallowed by the duplicate check.
        q.requeue(b, refined: u("https://b.com"), error: nil)
        #expect(q.pop()?.request == b)
    }

    /// Links that arrive while the app is still starting wait until it's ready.
    @Test func heldQueueWaitsUntilReleased() {
        var q = LinkQueue(held: true)
        _ = q.push(LinkRequest(url: u("https://a.com")))
        #expect(q.pop() == nil)
        #expect(!q.isEmpty)
        q.release()
        #expect(q.pop()?.request.url == u("https://a.com"))
    }

    /// Final review I7: lowering the limit trims right away.
    @Test func historyTrim() {
        var h = History()
        for i in 0..<5 { h.add(entry("https://\(i).com", at: TimeInterval(i)), limit: 10) }
        h.trim(to: 2)
        #expect(h.entries.map(\.refined.host) == ["4.com", "3.com"])
        h.trim(to: 0)
        #expect(h.entries.isEmpty)
    }

    /// Final review I6: only web and file links are routed.
    @Test func routableSchemes() {
        #expect(URLInput.isRoutable(u("https://a.com")))
        #expect(URLInput.isRoutable(u("HTTP://a.com")))
        #expect(URLInput.isRoutable(URL(fileURLWithPath: "/tmp/a.html")))
        #expect(!URLInput.isRoutable(u("javascript:alert(1)")))
        #expect(!URLInput.isRoutable(u("chrome://settings")))
        #expect(!URLInput.isRoutable(u("https:")))
    }

    @Test func typedInput() {
        #expect(URLInput.typed("github.com") == u("https://github.com"))
        #expect(URLInput.typed("  github.com/example ") == u("https://github.com/example"))
        #expect(URLInput.typed("http://x.y") == u("http://x.y"))
        #expect(URLInput.typed("localhost:3000") == u("https://localhost:3000"))
        #expect(URLInput.typed("hello world") == nil)
        #expect(URLInput.typed("notes") == nil)
        #expect(URLInput.typed("") == nil)
        #expect(URLInput.typed("ftp://x.y") == nil)
    }

    /// The digit row by position, so AZERTY's unshifted `&` still means 1.
    @Test func digitRowKeyCodes() {
        let codes: [UInt16] = [18, 19, 20, 21, 23, 22, 26, 28, 25, 29]
        #expect(codes.map { PickerInput.digit(forKeyCode: $0) } == ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"])
        #expect(PickerInput.digit(forKeyCode: 0) == nil) // A
        #expect(PickerInput.digit(forKeyCode: 83) == nil) // keypad 1: its character is already a digit
    }

    /// Only a full web link on the clipboard counts, not any dotted word.
    @Test func webLinkInput() {
        #expect(URLInput.webLink(" https://github.com/x ") == u("https://github.com/x"))
        #expect(URLInput.webLink("HTTP://x.y") == u("HTTP://x.y"))
        #expect(URLInput.webLink("config.json") == nil)
        #expect(URLInput.webLink("github.com") == nil)
        #expect(URLInput.webLink("ftp://x.y") == nil)
    }

    @Test func incomingInput() {
        let spaced = URLInput.incoming("https://example.com/a b")
        #expect(spaced?.absoluteString == "https://example.com/a%20b")
        #expect(URLInput.incoming("https://example.com/café") != nil)
        #expect(URLInput.incoming("https://example.com/x?y=1") == u("https://example.com/x?y=1"))
        // Final review I5: existing escapes survive when other characters need encoding.
        #expect(URLInput.incoming("https://example.com/x?a=%2F&b=é")?.absoluteString == "https://example.com/x?a=%2F&b=%C3%A9")
        #expect(URLInput.incoming("https://example.com/?q=caf%C3%A9 bar")?.absoluteString == "https://example.com/?q=caf%C3%A9%20bar")
        #expect(URLInput.typed("example.com/?a=%2F&b=é")?.absoluteString == "https://example.com/?a=%2F&b=%C3%A9")
    }

    @Test func shortcutAssignment() {
        #expect(PickerShortcuts.assign([nil, "z", nil, "1"]) == ["1", "z", "2", "3"])
        #expect(PickerShortcuts.assign([nil, "Z"]) == ["1", "z"])
        #expect(PickerShortcuts.assign([nil, "a", "a"]) == ["1", "a", "2"])
        let many = PickerShortcuts.assign(Array(repeating: nil, count: 12))
        #expect(many == ["1", "2", "3", "4", "5", "6", "7", "8", "9", nil, nil, nil])
    }

    @Test func letterShortcutInput() {
        #expect(PickerShortcuts.letter(from: "p") == "p")
        #expect(PickerShortcuts.letter(from: "pQ") == "q")   // typing over the old letter
        #expect(PickerShortcuts.letter(from: "3") == nil)    // digits are the automatic 1-9
        #expect(PickerShortcuts.letter(from: "é") == nil)
        #expect(PickerShortcuts.letter(from: "-") == nil)
        #expect(PickerShortcuts.letter(from: "") == nil)
    }

    @Test func recordedShortcut() {
        // Base key from the event, modifiers in any order: stored in display order.
        let ok = Hotkey.recorded(key: "P", modifiers: [.command, .control, .option])
        #expect(ok.hotkey == Hotkey(key: "p", modifiers: [.control, .option, .command]))
        #expect(ok.problem == nil)
        #expect(ok.hotkey.display == "⌃⌥⌘P")
        #expect(Hotkey.recorded(key: "p", modifiers: [.command]).problem != nil)
        #expect(Hotkey.recorded(key: "§", modifiers: [.control, .option]).problem == "Use a letter a-z or a digit 0-9.")
        #expect(Hotkey.default.display == "⌥⌘L")
    }

    @Test func claimingALetter() {
        // Free letter: just set.
        #expect(PickerShortcuts.claim("w", at: 1, in: [nil, nil]) == .init(keys: [nil, "w"], takenFrom: nil))
        // Clash: the new target takes it, the other loses it.
        #expect(PickerShortcuts.claim("w", at: 1, in: ["w", nil, "p"]) == .init(keys: [nil, "w", "p"], takenFrom: 0))
        // Same target again, or removing: nothing taken.
        #expect(PickerShortcuts.claim("w", at: 0, in: ["w", nil]) == .init(keys: ["w", nil], takenFrom: nil))
        #expect(PickerShortcuts.claim(nil, at: 0, in: ["w", "p"]) == .init(keys: [nil, "p"], takenFrom: nil))
        // Case is ignored.
        #expect(PickerShortcuts.claim("W", at: 1, in: ["w", nil]) == .init(keys: [nil, "w"], takenFrom: 0))
    }

    @Test func pickerInputModes() {
        let keys: [String?] = ["1", "2", "w"]
        #expect(PickerInput.action(for: .character("2"), modifiers: [], mode: .picker, shortcuts: keys) == .open(index: 1))
        #expect(PickerInput.action(for: .character("w"), modifiers: [], mode: .picker, shortcuts: keys) == .open(index: 2))
        #expect(PickerInput.action(for: .character("2"), modifiers: [.shift], mode: .picker, shortcuts: keys) == .alwaysOpen(index: 1))
        #expect(PickerInput.action(for: .character("x"), modifiers: [], mode: .picker, shortcuts: keys) == nil)
        #expect(PickerInput.action(for: .character("c"), modifiers: [.command], mode: .picker, shortcuts: keys) == .copy)

        #expect(PickerInput.action(for: .character("2"), modifiers: [], mode: .palette, shortcuts: keys) == nil)
        #expect(PickerInput.action(for: .character("2"), modifiers: [.command], mode: .palette, shortcuts: keys) == .open(index: 1))
        #expect(PickerInput.action(for: .character("2"), modifiers: [.command, .shift], mode: .palette, shortcuts: keys) == .alwaysOpen(index: 1))
        #expect(PickerInput.action(for: .character("c"), modifiers: [.command], mode: .palette, shortcuts: keys) == nil)

        for mode in [PickerMode.picker, .palette] {
            #expect(PickerInput.action(for: .escape, modifiers: [], mode: mode, shortcuts: keys) == .cancel)
            #expect(PickerInput.action(for: .enter, modifiers: [], mode: mode, shortcuts: keys) == .confirm)
            #expect(PickerInput.action(for: .up, modifiers: [], mode: mode, shortcuts: keys) == .moveUp)
            #expect(PickerInput.action(for: .down, modifiers: [], mode: mode, shortcuts: keys) == .moveDown)
        }
    }
}
