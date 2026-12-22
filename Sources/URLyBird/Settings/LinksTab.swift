import SwiftUI
import URLyBirdCore

struct LinksTab: View {
    let model: AppModel

    var body: some View {
        Form {
            Section("Clean up links before opening") {
                Toggle("Unwrap redirect links (Outlook SafeLinks, Google, LinkedIn, Facebook, Slack...)", isOn: model.binding(\.refine.unwrap))
                Toggle("Remove tracking parameters (utm_*, fbclid, gclid...)", isOn: model.binding(\.refine.clean))
                ListField(title: "Also remove", prompt: "e.g. si, ref", values: model.binding(\.refine.extraParams))
                ListField(title: "Never clean links on", prompt: "e.g. example.com", values: model.binding(\.refine.exceptDomains))
            }
            Section("Recent links") {
                Stepper(value: historyLimit, in: 0...1000, step: 50) {
                    Text(model.config.historyLimit == 0 ? "History off" : "Keep the last \(model.config.historyLimit) links")
                }
                Text("Stored only on this Mac, not in the synced config file.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Clear History", role: .destructive) { model.historyStore.clear() }
                    .disabled(model.historyStore.history.entries.isEmpty)
            }
        }
        .formStyle(.grouped)
    }

    /// Changing the limit trims stored history right away.
    private var historyLimit: Binding<Int> {
        let base = model.binding(\.historyLimit)
        return Binding(
            get: { base.wrappedValue },
            set: { value in
                base.wrappedValue = value
                model.historyStore.trim(to: value)
            }
        )
    }
}

/// Comma-separated list, edited as free text and saved on ⏎ or when focus leaves.
private struct ListField: View {
    let title: String
    let prompt: String
    @Binding var values: [String]
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(title, text: $text, prompt: Text(prompt))
            .focused($focused)
            .onSubmit(commit)
            .onChange(of: focused) { _, isFocused in if !isFocused { commit() } }
            .onAppear { text = values.joined(separator: ", ") }
            .onChange(of: values) { _, new in if !focused { text = new.joined(separator: ", ") } }
    }

    private func commit() {
        let parsed = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if parsed != values { values = parsed }
        text = parsed.joined(separator: ", ")
    }
}
