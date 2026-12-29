import AppKit
import SwiftUI
import URLyBirdBrowsers
import URLyBirdCore

struct RulesTab: View {
    let model: AppModel
    @State private var rules: [Rule] = []
    @State private var editing: Rule?
    @State private var testText = ""
    /// Deleted rules, newest last, while the Undo bar shows: each Undo puts
    /// back one, in reverse order.
    @State private var deleted: [Deleted] = []
    @State private var selection: Set<UUID> = []

    private struct Deleted: Equatable {
        let rule: Rule
        let index: Int
        let id = UUID()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Rules are checked top to bottom; the first match opens the link without the picker. Hold ⌥ while clicking a link to always get the picker.")
                .font(.callout)
                .foregroundStyle(.secondary)
            List(selection: $selection) {
                ForEach($rules) { $rule in
                    RuleRow(
                        enabled: $rule.enabled,
                        icon: model.icon(forApp: Target(id: rule.target)?.app),
                        title: rule.name ?? summary(rule),
                        subtitle: rule.name == nil ? nil : summary(rule),
                        badges: RuleDescription.badges(rule) { model.appName(forBundleId: $0) }
                    ) {
                        delete(rule)
                    }
                }
                .onMove { from, to in
                    rules.move(fromOffsets: from, toOffset: to)
                    model.saveRules(rules)
                }
                if !suggestions.isEmpty {
                    Section("Suggestions") {
                        // Suggestions get a new UUID each time they're built, so key them by content.
                        ForEach(suggestions, id: \.suggestionKey) { rule in
                            HStack(spacing: 10) {
                                RuleIcon(icon: model.icon(forApp: Target(id: rule.target)?.app))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rule.name ?? summary(rule)).lineLimit(1)
                                    Text(summary(rule)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Button {
                                    rules.append(rule)
                                    model.saveRules(rules)
                                } label: { Label("Add", systemImage: "plus") }
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            // The list's own double-click and context menu: a tap gesture on the
            // rows would swallow the mouse-down that starts drag to reorder.
            .contextMenu(forSelectionType: UUID.self) { ids in
                if ids.count == 1, let rule = rules.first(where: { ids.contains($0.id) }) {
                    Button("Edit...") { editing = rule }
                    Button("Delete", role: .destructive) { delete(rule) }
                }
            } primaryAction: { ids in
                if ids.count == 1, let rule = rules.first(where: { ids.contains($0.id) }) { editing = rule }
            }
            .onChange(of: rules.map(\.enabled)) { old, new in
                if old.count == new.count, old != new { model.saveRules(rules) }
            }
            HStack {
                Button("Add Rule") {
                    Task {
                        // A copied link is usually the one the rule is for.
                        let host = await model.clipboardLink()?.host ?? ""
                        editing = Rule(matcher: .domain(host), target: model.catalog.first?.id ?? "")
                    }
                }
                Spacer()
                if let last = deleted.last {
                    UndoBar(name: last.rule.name ?? summary(last.rule), more: deleted.count - 1, undo: undoKey)
                }
            }
            .animation(.easeOut(duration: 0.2), value: deleted)
            GroupBox("Test a link") {
                VStack(alignment: .leading, spacing: 6) {
                    TextField("https://...", text: $testText)
                    if let result = testResult {
                        Text(result.refined).font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        Text(result.outcome).font(.callout)
                    }
                }
                .padding(4)
            }
        }
        .padding(20)
        .onAppear { rules = model.config.rules }
        .onChange(of: model.config.rules) { rules = model.config.rules }
        .sheet(item: $editing) { rule in
            RuleEditor(model: model, rule: rule) { saved in
                if let i = rules.firstIndex(where: { $0.id == saved.id }) { rules[i] = saved } else { rules.append(saved) }
                model.saveRules(rules)
            }
        }
    }

    private var suggestions: [Rule] {
        NativeAppAdapter.suggestedRules(installed: model.apps).filter { s in
            !rules.contains { $0.matcher == s.matcher && $0.target == s.target }
        }
    }

    private func targetLabel(_ id: String) -> String { model.targetLabel(id) }

    private func summary(_ rule: Rule) -> String {
        RuleDescription.summary(rule, targetLabel: targetLabel)
    }

    /// Removes at once; the Undo bar can put it back for a few seconds.
    private func delete(_ rule: Rule) {
        guard let index = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        rules.remove(at: index)
        model.saveRules(rules)
        deleted.append(Deleted(rule: rule, index: index))
        hideUndoLater()
    }

    /// The bar goes 5 s after the last delete or undo.
    private func hideUndoLater() {
        let snapshot = deleted
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(5))
            if deleted == snapshot { deleted = [] }
        }
    }

    /// Undo button and ⌘Z. While typing in a field, ⌘Z belongs to the field.
    private func undoKey() {
        if NSApp.currentEvent?.type == .keyDown,
           let editor = NSApp.keyWindow?.firstResponder as? NSTextView,
           let undo = editor.undoManager, undo.canUndo {
            undo.undo()
            return
        }
        undoDelete()
    }

    private func undoDelete() {
        guard let last = deleted.popLast() else { return }
        if !deleted.isEmpty { hideUndoLater() }
        guard !rules.contains(where: { $0.id == last.rule.id }) else { return }
        // The list may have changed meanwhile (e.g. config.json edited), so clamp.
        rules.insert(last.rule, at: min(last.index, rules.count))
        model.saveRules(rules)
    }

    private var testResult: (refined: String, outcome: String)? {
        guard let url = URLInput.typed(testText) else { return nil }
        let refined = Refiner(settings: model.config.refine).refine(url)
        let catalog = model.catalog
        let rule = RuleEngine.firstMatch(in: rules, url: refined, sourceApp: nil, date: Date(), calendar: .current) { rule in
            catalog.contains { $0.id == rule.target && $0.available } // same fall-through as real links
        }
        let outcome = rule.map { r in r.name.map { "Rule \"\($0)\" → \(targetLabel(r.target))" } ?? "Rule \(summary(r))" } ?? "No rule matches → picker"
        return (refined.absoluteString, outcome + " (rules that need a source app are skipped here)")
    }
}

private extension Rule {
    /// Stable identity for a suggested rule: what it matches and where it goes.
    var suggestionKey: String { "\(target) \(matcher?.kind ?? "") \(matcher?.value ?? "")" }
}

/// One rule: its target's icon, a readable line and badges for extra conditions.
/// Double-click and the context menu come from the list (`primaryAction`).
private struct RuleRow: View {
    @Binding var enabled: Bool
    let icon: NSImage?
    let title: String
    let subtitle: String?
    let badges: [String]
    let delete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: $enabled).labelsHidden().help("Use this rule")
            RuleIcon(icon: icon)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).lineLimit(1).truncationMode(.middle)
                if subtitle != nil || !badges.isEmpty {
                    HStack(spacing: 4) {
                        if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                        ForEach(badges, id: \.self) { Badge(text: $0) }
                    }
                }
            }
            Spacer()
            Button(role: .destructive, action: delete) { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .help("Delete (you can undo)")
        }
        .opacity(enabled ? 1 : 0.55)
        .help("Double-click to edit")
    }
}

private struct RuleIcon: View {
    let icon: NSImage?

    var body: some View {
        if let icon {
            Image(nsImage: icon).resizable().frame(width: 20, height: 20)
        } else {
            Image(systemName: "questionmark.app.dashed").frame(width: 20, height: 20).foregroundStyle(.secondary)
        }
    }
}

private struct Badge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
            .lineLimit(1)
    }
}

/// "Deleted "GitHub" · Undo", with ⌘Z while it shows; "and 2 more" when
/// several deletes can still be undone.
private struct UndoBar: View {
    let name: String
    let more: Int
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text("Deleted \u{201C}\(name)\u{201D}").lineLimit(1).truncationMode(.middle)
            if more > 0 { Text("and \(more) more").foregroundStyle(.secondary).fixedSize() }
            Text("·").foregroundStyle(.secondary)
            Button("Undo", action: undo)
                .buttonStyle(.borderless)
                .keyboardShortcut("z", modifiers: .command)
        }
        .font(.callout)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .fieldWell(active: false)
        .transition(.opacity.combined(with: .move(edge: .trailing)))
    }
}
