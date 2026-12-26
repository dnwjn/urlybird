import AppKit
import SwiftUI
import URLyBirdCore

struct RuleEditor: View {
    let model: AppModel
    let onSave: (Rule) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var rule: Rule
    @State private var matchURL: Bool
    @State private var matcherKind: String
    @State private var matcherValue: String
    @State private var useTime: Bool
    @State private var days: Set<Int>
    @State private var from: Date
    @State private var to: Date
    @State private var sourceApps: [String]

    init(model: AppModel, rule: Rule, onSave: @escaping (Rule) -> Void) {
        self.model = model
        self.onSave = onSave
        _rule = State(initialValue: rule)
        _matchURL = State(initialValue: rule.matcher != nil)
        _matcherKind = State(initialValue: rule.matcher?.kind ?? "domain")
        _matcherValue = State(initialValue: rule.matcher?.value ?? "")
        _useTime = State(initialValue: rule.time != nil)
        _days = State(initialValue: rule.time?.days ?? [1, 2, 3, 4, 5])
        _from = State(initialValue: Self.date(rule.time?.from ?? ClockTime(hour: 9, minute: 0)))
        _to = State(initialValue: Self.date(rule.time?.to ?? ClockTime(hour: 17, minute: 0)))
        _sourceApps = State(initialValue: rule.sourceApps ?? [])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                TextField("Name", text: Binding(get: { rule.name ?? "" }, set: { rule.name = $0.isEmpty ? nil : $0 }))

                Section("Link") {
                    Toggle("Match the link", isOn: $matchURL)
                    if matchURL {
                        Picker("Kind", selection: $matcherKind) {
                            Text("Domain (and subdomains)").tag("domain")
                            Text("Host (exact)").tag("host")
                            Text("Starts with").tag("prefix")
                            Text("Regular expression").tag("regex")
                        }
                        TextField(placeholder, text: $matcherValue)
                    }
                }

                Section("From app") {
                    ForEach(sourceApps, id: \.self) { id in
                        HStack {
                            if let icon = model.icon(forApp: id) { Image(nsImage: icon).resizable().frame(width: 16, height: 16) }
                            Text(appName(id))
                            Spacer()
                            Button { sourceApps.removeAll { $0 == id } } label: { Image(systemName: "minus.circle") }
                                .buttonStyle(.borderless)
                        }
                    }
                    Menu("Add App") {
                        ForEach(runningApps, id: \.self) { id in
                            Button(appName(id)) { if !sourceApps.contains(id) { sourceApps.append(id) } }
                        }
                        Divider()
                        Button("Choose...") { chooseApp() }
                    }
                }

                Section("Time") {
                    Toggle("Only at certain times", isOn: $useTime)
                    if useTime {
                        HStack(spacing: 4) {
                            ForEach(1...7, id: \.self) { day in
                                let on = days.contains(day)
                                Button(Self.dayNames[day - 1]) { if on { days.remove(day) } else { days.insert(day) } }
                                    .buttonStyle(.bordered)
                                    .tint(on ? .accentColor : .secondary)
                            }
                        }
                        DatePicker("From", selection: $from, displayedComponents: .hourAndMinute)
                        DatePicker("To", selection: $to, displayedComponents: .hourAndMinute)
                    }
                }

                Section("Open in") {
                    Picker("Target", selection: $rule.target) {
                        ForEach(model.catalog) { item in Text(item.label).tag(item.id) }
                        if !model.catalog.contains(where: { $0.id == rule.target }) {
                            Text("\(rule.target) (missing)").tag(rule.target)
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                if let problem { Text(problem).font(.caption).foregroundStyle(.red) }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button("Save") {
                    onSave(built)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(problem != nil)
            }
            .padding(16)
        }
        .frame(width: 480, height: 580)
    }

    private var placeholder: String {
        switch matcherKind {
        case "prefix": "https://github.com/example"
        case "regex": "^https://.*\\.atlassian\\.net/"
        default: "github.com"
        }
    }

    private var built: Rule {
        var r = rule
        let value = matcherValue.trimmingCharacters(in: .whitespaces)
        r.matcher = matchURL ? Self.matcher(kind: matcherKind, value: value) : nil
        r.sourceApps = sourceApps.isEmpty ? nil : sourceApps
        r.time = useTime ? TimeCondition(days: days, from: Self.clock(from), to: Self.clock(to)) : nil
        return r
    }

    private var problem: String? {
        let r = built
        if r.matcher == nil && r.sourceApps == nil && r.time == nil { return "Add at least one condition." }
        if let m = r.matcher, m.value.isEmpty { return "Enter what the link should match." }
        if case .regex(let p) = r.matcher, (try? NSRegularExpression(pattern: p)) == nil { return "That regular expression isn't valid." }
        if useTime && days.isEmpty { return "Pick at least one day." }
        if r.target.isEmpty { return "Pick a target." }
        return nil
    }

    private var runningApps: [String] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap(\.bundleIdentifier)
            .filter { $0 != Bundle.main.bundleIdentifier }
            .sorted { appName($0).localizedCaseInsensitiveCompare(appName($1)) == .orderedAscending }
    }

    private func appName(_ id: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return id }
        return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else { return }
        if !sourceApps.contains(id) { sourceApps.append(id) }
    }

    static let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    static func matcher(kind: String, value: String) -> URLMatcher {
        switch kind {
        case "host": .host(URLMatcher.hostValue(value)) // a pasted link becomes its host
        case "prefix": .prefix(value)
        case "regex": .regex(value)
        default: .domain(URLMatcher.hostValue(value))
        }
    }

    static func date(_ t: ClockTime) -> Date {
        Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: Date()) ?? Date()
    }

    static func clock(_ d: Date) -> ClockTime {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return ClockTime(hour: c.hour ?? 0, minute: c.minute ?? 0)
    }
}
