import SwiftUI
import URLyBirdCore

struct LinksTab: View {
    let model: AppModel

    var body: some View {
        Form {
            Section("Clean up links before opening") {
                Toggle("Unwrap redirect links (Outlook SafeLinks, Google, LinkedIn, Facebook, Slack...)", isOn: model.binding(\.refine.unwrap))
                Toggle("Remove tracking parameters (utm_*, fbclid, gclid...)", isOn: model.binding(\.refine.clean))
                PillListField(title: "Also remove", prompt: "e.g. si, ref", values: model.binding(\.refine.extraParams))
                PillListField(title: "Never clean links on", prompt: "e.g. example.com", values: model.binding(\.refine.exceptDomains), normalize: URLMatcher.hostValue)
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
