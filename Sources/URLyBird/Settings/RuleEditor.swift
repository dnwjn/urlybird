import AppKit
import SwiftUI
import URLyBirdCore

/// Edits one rule as a sentence: "Links on [site] open in [target]", with a
/// live check of what the link part matches. Source app and time sit under
/// "More conditions", open only when the rule uses them.
struct RuleEditor: View {
    let model: AppModel
    let onSave: (Rule) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var draft: RuleDraft
    @State private var moreConditions: Bool
    @State private var tryText: String
    /// A new rule starts with an empty link: hold back "Enter what the link
    /// should match." until it was typed in (Save stays disabled meanwhile).
    @State private var linkTouched: Bool

    init(model: AppModel, rule: Rule, onSave: @escaping (Rule) -> Void) {
        self.model = model
        self.onSave = onSave
        let draft = RuleDraft(rule: rule)
        _draft = State(initialValue: draft)
        _moreConditions = State(initialValue: draft.hasMoreConditions)
        _tryText = State(initialValue: "")
        _linkTouched = State(initialValue: !draft.value.isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                linkSection
                conditionsSection
                Section {
                    TextField("Name", text: $draft.name, prompt: Text(summary))
                } footer: {
                    Text("Optional. Without one, the Rules list shows the rule itself.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    onSave(draft.rule)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!draft.problems.isEmpty)
            }
            .padding(16)
        }
        .frame(width: 500, height: 600)
        .task {
            if tryText.isEmpty, let link = await model.clipboardLink() { tryText = link.absoluteString }
        }
    }

    // MARK: Link and target

    private var linkSection: some View {
        Section {
            if draft.kind != .any {
                TextField("Links on", text: $draft.value, prompt: Text(placeholder))
                    .font(.body.monospaced())
                    .onChange(of: draft.value) { linkTouched = true }
            }
            Picker(draft.kind == .any ? "Links" : "Match", selection: $draft.kind) {
                Text("Any link").tag(RuleDraft.Kind.any)
                Divider()
                Text("Domain and subdomains").tag(RuleDraft.Kind.domain)
                Text("Exact host").tag(RuleDraft.Kind.host)
                Text("Starts with").tag(RuleDraft.Kind.prefix)
                Text("Regular expression").tag(RuleDraft.Kind.regex)
            }
            if draft.kind != .any { linkCheck }
            problem(.conditions)

            Picker("open in", selection: $draft.target) {
                ForEach(model.catalog) { item in
                    Label {
                        Text(item.available ? item.label : "\(item.label) (not on this Mac)")
                    } icon: {
                        if let icon = model.menuIcon(forApp: item.target.app) { Image(nsImage: icon) }
                    }
                    .tag(item.id)
                }
                if !draft.target.isEmpty, !model.catalog.contains(where: { $0.id == draft.target }) {
                    // Kept so the rule shows where it points; dimmed, as it can't be picked again.
                    Text(model.targetLabel(draft.target)).tag(draft.target).disabled(true)
                }
            }
            problem(.target)
        }
    }

    /// What the link part matches, right under it.
    @ViewBuilder private var linkCheck: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let saved = draft.savedValue {
                Text("Saved as \(saved)").font(.caption).foregroundStyle(.secondary)
            }
            if let message = linkProblem {
                Text(message).font(.caption).foregroundStyle(ControlStyle.error)
            } else if draft.kind == .domain || draft.kind == .host {
                HStack(spacing: 6) {
                    ForEach(RuleDescription.examples(draft.matcher), id: \.host) { example in
                        ExampleChip(host: example.host, matches: example.matches)
                    }
                }
            } else {
                HStack(spacing: 8) {
                    TextField("Try a link", text: $tryText, prompt: Text("Try a link"))
                        .textFieldStyle(.plain)
                        .font(.callout.monospaced())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .fieldWell(active: false)
                    tryResult
                }
            }
        }
    }

    @ViewBuilder private var tryResult: some View {
        if let url = URLInput.typed(tryText), let matcher = draft.matcher {
            // Rules see the cleaned link, so check that one too.
            let matches = matcher.matches(Refiner(settings: model.config.refine).refine(url))
            Label(matches ? "matches" : "doesn't match", systemImage: matches ? "checkmark.circle.fill" : "xmark.circle")
                .font(.caption)
                .foregroundStyle(matches ? Color.green : Color.secondary)
                .fixedSize()
        }
    }

    // MARK: More conditions

    private var conditionsSection: some View {
        Section {
            DisclosureGroup(isExpanded: $moreConditions) {
                LabeledContent("From app") {
                    FlowLayout(spacing: 5) {
                        ForEach(draft.sourceApps, id: \.self) { id in
                            Pill(value: model.appName(forBundleId: id), icon: model.icon(forApp: id)) {
                                draft.sourceApps.removeAll { $0 == id }
                            }
                        }
                        Menu("Add app") {
                            ForEach(runningApps, id: \.self) { id in
                                Button(model.appName(forBundleId: id)) { add(id) }
                            }
                            Divider()
                            Button("Choose...") { chooseApp() }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                    .frame(maxWidth: 300, alignment: .trailing)
                }

                Toggle("Only at certain times", isOn: $draft.useTime)
                if draft.useTime {
                    DayPicker(days: $draft.days)
                    problem(.days)
                    HStack {
                        DatePicker("From", selection: time(\.from), displayedComponents: .hourAndMinute)
                        Text("–").foregroundStyle(.secondary)
                        DatePicker("to", selection: time(\.to), displayedComponents: .hourAndMinute)
                            .labelsHidden()
                    }
                    if let hint = RuleDescription.timeHint(TimeCondition(days: draft.days, from: draft.from, to: draft.to)) {
                        Text(hint).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text("More conditions")
                    let conditions = RuleDescription.conditions(draft.rule) { model.appName(forBundleId: $0) }
                    if !conditions.isEmpty {
                        Text("· " + conditions).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
        }
    }

    // MARK: Helpers

    private var linkProblem: String? {
        draft.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !linkTouched ? nil : draft.problems[.link]
    }

    @ViewBuilder private func problem(_ field: RuleDraft.Field) -> some View {
        if let message = draft.problems[field] {
            Text(message).font(.caption).foregroundStyle(ControlStyle.error)
        }
    }

    private var summary: String {
        RuleDescription.summary(draft.rule, targetLabel: model.targetLabel)
    }

    private var placeholder: String {
        switch draft.kind {
        case .prefix: "https://github.com/example"
        case .regex: "^https://.*\\.atlassian\\.net/"
        default: "github.com"
        }
    }

    private func time(_ keyPath: WritableKeyPath<RuleDraft, ClockTime>) -> Binding<Date> {
        Binding(get: { Self.date(draft[keyPath: keyPath]) }, set: { draft[keyPath: keyPath] = Self.clock($0) })
    }

    private func add(_ id: String) {
        if !draft.sourceApps.contains(id) { draft.sourceApps.append(id) }
    }

    private var runningApps: [String] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap(\.bundleIdentifier)
            .filter { $0 != Bundle.main.bundleIdentifier }
            .sorted { model.appName(forBundleId: $0).localizedCaseInsensitiveCompare(model.appName(forBundleId: $1)) == .orderedAscending }
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else { return }
        add(id)
    }

    static func date(_ t: ClockTime) -> Date {
        Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: Date()) ?? Date()
    }

    static func clock(_ d: Date) -> ClockTime {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return ClockTime(hour: c.hour ?? 0, minute: c.minute ?? 0)
    }
}

/// One example host with whether the rule takes it.
private struct ExampleChip: View {
    let host: String
    let matches: Bool

    var body: some View {
        HStack(spacing: 3) {
            Text(host).font(.caption.monospaced())
            Image(systemName: matches ? "checkmark" : "xmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(matches ? Color.green : Color.secondary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .foregroundStyle(matches ? .primary : .secondary)
        .background(Capsule().fill(Color.primary.opacity(matches ? 0.08 : 0.04)))
        .overlay(Capsule().strokeBorder(ControlStyle.edge))
        .accessibilityLabel("\(host) \(matches ? "matches" : "doesn't match")")
    }
}
