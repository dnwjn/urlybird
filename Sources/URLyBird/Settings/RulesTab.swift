import SwiftUI
import URLyBirdBrowsers
import URLyBirdCore

struct RulesTab: View {
    let model: AppModel
    @State private var rules: [Rule] = []
    @State private var editing: Rule?
    @State private var testText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Rules are checked top to bottom; the first match opens the link without the picker. Hold ⌥ while clicking a link to always get the picker.")
                .font(.callout)
                .foregroundStyle(.secondary)
            List {
                ForEach($rules) { $rule in
                    HStack {
                        Toggle("", isOn: $rule.enabled).labelsHidden()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.name ?? summary(rule)).lineLimit(1)
                            Text("→ " + targetLabel(rule.target)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Edit") { editing = rule }.buttonStyle(.borderless)
                        Button(role: .destructive) {
                            rules.removeAll { $0.id == rule.id }
                            model.saveRules(rules)
                        } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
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
                            HStack {
                                Text("\(rule.name ?? "") (\(rule.matcher?.value ?? ""))")
                                Spacer()
                                Button("Add") {
                                    rules.append(rule)
                                    model.saveRules(rules)
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            .onChange(of: rules.map(\.enabled)) { old, new in
                if old.count == new.count, old != new { model.saveRules(rules) }
            }
            HStack {
                Button("Add Rule") {
                    editing = Rule(matcher: .domain(""), target: model.catalog.first?.id ?? "")
                }
                Spacer()
            }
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

    private func targetLabel(_ id: String) -> String {
        model.catalog.first { $0.id == id }?.label ?? "\(id) (missing)"
    }

    private func summary(_ rule: Rule) -> String {
        var parts: [String] = []
        if let m = rule.matcher { parts.append("\(m.kind) \(m.value)") }
        if let apps = rule.sourceApps, !apps.isEmpty { parts.append("from " + apps.joined(separator: ", ")) }
        if let t = rule.time { parts.append("\(t.from.string)–\(t.to.string)") }
        return parts.isEmpty ? "Rule" : parts.joined(separator: " · ")
    }

    private var testResult: (refined: String, outcome: String)? {
        guard let url = URLInput.typed(testText) else { return nil }
        let refined = Refiner(settings: model.config.refine).refine(url)
        let catalog = model.catalog
        let rule = RuleEngine.firstMatch(in: rules, url: refined, sourceApp: nil, date: Date(), calendar: .current) { rule in
            catalog.contains { $0.id == rule.target && $0.available } // same fall-through as real links
        }
        let outcome = rule.map { "Rule \"\($0.name ?? summary($0))\" → \(targetLabel($0.target))" } ?? "No rule matches → picker"
        return (refined.absoluteString, outcome + " (rules that need a source app are skipped here)")
    }
}

private extension Rule {
    /// Stable identity for a suggested rule: what it matches and where it goes.
    var suggestionKey: String { "\(target) \(matcher?.kind ?? "") \(matcher?.value ?? "")" }
}
