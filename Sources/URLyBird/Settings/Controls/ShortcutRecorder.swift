import AppKit
import SwiftUI
import URLyBirdCore

/// A global shortcut shown as keycaps. Click to record a new one: a valid
/// combination saves at once, an invalid one shakes and says why, and Esc or
/// any click cancels.
struct ShortcutRecorder: View {
    let hotkey: Hotkey
    var defaultHotkey: Hotkey = .default
    /// Told when recording starts and stops (to pause the real shortcut).
    var onRecording: (Bool) -> Void = { _ in }
    let onChange: (Hotkey) -> Void

    @State private var recording = false
    @State private var held: Set<Modifier> = []
    @State private var problem: String?
    @State private var shakes: CGFloat = 0
    @State private var listener = KeyListener()
    /// When a click ended recording: the button's own action for that click must not restart it.
    @State private var stoppedByClick: Date?

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 6) {
                if !recording && hotkey != defaultHotkey {
                    Button { onChange(defaultHotkey) } label: { Image(systemName: "arrow.counterclockwise") }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                        .help("Reset to \(defaultHotkey.display)")
                }
                Button(action: toggle) { well }
                    .buttonStyle(.plain)
                    .shake(shakes)
                    .help(recording ? "Press the new shortcut, or Esc to cancel" : "Click to record a new shortcut")
                    .accessibilityLabel(recording ? "Recording shortcut" : "Shortcut \(hotkey.display)")
            }
            if recording {
                Text(problem ?? "Type a shortcut. Esc cancels.")
                    .font(.caption)
                    .foregroundStyle(problem == nil ? Color.secondary : ControlStyle.note)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onDisappear { stop() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private var well: some View {
        HStack(spacing: 3) {
            if recording {
                if held.isEmpty {
                    Text("Type shortcut").foregroundStyle(.secondary)
                } else {
                    ForEach(Modifier.displayOrder.filter(held.contains), id: \.self) { Keycap(label: $0.symbol) }
                    Text("...").foregroundStyle(.secondary)
                }
            } else {
                ForEach(Modifier.displayOrder.filter(hotkey.modifiers.contains), id: \.self) { Keycap(label: $0.symbol) }
                Keycap(label: hotkey.key.uppercased())
            }
        }
        .frame(minWidth: 130, minHeight: 30)
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .fieldWell(active: recording)
    }

    private func toggle() {
        if let stoppedByClick, Date().timeIntervalSince(stoppedByClick) < 0.6 { return }
        recording ? stop() : start()
    }

    private func start() {
        recording = true
        held = []
        problem = nil
        onRecording(true)
        listener.start { event in
            switch event {
            case .click:
                stoppedByClick = Date()
                stop()
                return false
            case .modifiers(let mods):
                held = mods
                return true
            case .key(code: KeyListener.escape, _, _):
                stop()
                return true
            case .key(_, let character, let mods):
                let result = Hotkey.recorded(key: character, modifiers: mods)
                if let reason = result.problem {
                    problem = reason
                    shakeNow(&shakes)
                } else {
                    onChange(result.hotkey) // saved before the real shortcut resumes
                    stop()
                }
                return true
            }
        }
    }

    private func stop() {
        guard recording else { return }
        listener.stop()
        recording = false
        held = []
        problem = nil
        onRecording(false)
    }
}
