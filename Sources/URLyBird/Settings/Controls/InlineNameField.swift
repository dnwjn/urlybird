import SwiftUI

/// A name that reads as plain text. Double-click (or Rename in the context
/// menu) to edit: ⏎ or leaving the field saves, Esc reverts. ↺ goes back to
/// the default name. Saves once per rename, not on every keystroke.
struct InlineNameField: View {
    let name: String
    let defaultName: String
    let onCommit: (String) -> Void

    @State private var editing = false
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 4) {
            if editing {
                TextField("Name", text: $draft, prompt: Text(defaultName))
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .fieldWell(active: true)
                    .focused($focused)
                    .onSubmit(commit)
                    .onExitCommand(perform: cancel)
                    .onChange(of: focused) { _, isFocused in if !isFocused, editing { commit() } }
            } else {
                Text(name)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 5) // lines up with the field when editing
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2, perform: begin)
                    .help("Double-click to rename")
            }
            if editing || name != defaultName {
                Button {
                    editing = false
                    onCommit(defaultName)
                } label: { Image(systemName: "arrow.counterclockwise") }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("Use the default name, \(defaultName)")
            }
        }
        .contextMenu { Button("Rename", action: begin) }
    }

    private func begin() {
        draft = name
        editing = true
        Task { @MainActor in focused = true } // once the field exists
    }

    private func commit() {
        guard editing else { return }
        editing = false
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let new = trimmed.isEmpty ? defaultName : trimmed
        if new != name { onCommit(new) }
    }

    private func cancel() {
        editing = false
    }
}
