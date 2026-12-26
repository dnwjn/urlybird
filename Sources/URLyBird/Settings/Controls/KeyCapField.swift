import AppKit
import SwiftUI
import URLyBirdCore

/// A target's optional picker letter as one keycap. Click, then press a
/// letter; ⌫ removes it and Esc cancels. `onChange` returns a note to show
/// briefly, such as which target the letter was taken from.
struct KeyCapField: View {
    let letter: String?
    let onChange: (String?) -> String?

    @State private var recording = false
    @State private var note: String?
    @State private var noteID = 0
    @State private var shakes: CGFloat = 0
    @State private var listener = KeyListener()
    @State private var stoppedByClick: Date?

    var body: some View {
        HStack(spacing: 6) {
            if let note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(ControlStyle.note)
                    .lineLimit(1)
                    .transition(.opacity)
            } else if recording {
                Text("Press a letter").font(.caption).foregroundStyle(.secondary)
            }
            Button(action: toggle) { cap }
                .buttonStyle(.plain)
                .shake(shakes)
                .help(letter == nil ? "Add a letter shortcut for the picker" : "Picker shortcut \(letter!.uppercased()). Click to change")
                .accessibilityLabel(letter.map { "Shortcut \($0.uppercased())" } ?? "No shortcut")
        }
        .animation(.easeOut(duration: 0.15), value: note)
        .onDisappear { stop() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    /// The same in every state, so the column doesn't shift: empty, set, recording.
    static let size = CGSize(width: 26, height: 24)

    @ViewBuilder private var cap: some View {
        if recording {
            Text(letter?.uppercased() ?? " ")
                .font(ControlStyle.keycapFont)
                .frame(width: Self.size.width, height: Self.size.height)
                .fieldWell(active: true)
        } else if let letter {
            Keycap(label: letter.uppercased(), size: Self.size)
        } else {
            Image(systemName: "plus")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .frame(width: Self.size.width, height: Self.size.height)
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 2])).foregroundStyle(.tertiary))
                .contentShape(Rectangle())
        }
    }

    private func toggle() {
        if let stoppedByClick, Date().timeIntervalSince(stoppedByClick) < 0.6 { return }
        recording ? stop() : start()
    }

    private func start() {
        recording = true
        note = nil
        listener.start { event in
            switch event {
            case .click:
                stoppedByClick = Date()
                stop()
                return false
            case .modifiers:
                return false
            case .key(code: KeyListener.escape, _, _):
                stop()
            case .key(code: KeyListener.delete, _, _), .key(code: KeyListener.forwardDelete, _, _):
                show(onChange(nil))
                stop()
            case .key(_, let character, let mods):
                if !mods.subtracting([.shift]).isEmpty { return false } // ⌘W and friends keep working
                if let picked = PickerShortcuts.letter(from: character) {
                    show(onChange(picked))
                    stop()
                } else {
                    show(character.first?.isNumber == true ? "1-9 are assigned automatically" : "Use a letter a-z")
                    shakeNow(&shakes)
                }
            }
            return true
        }
    }

    private func stop() {
        listener.stop()
        recording = false
    }

    /// Shows `text` for a few seconds.
    private func show(_ text: String?) {
        note = text
        noteID += 1
        let id = noteID
        guard text != nil else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if noteID == id { note = nil }
        }
    }
}
