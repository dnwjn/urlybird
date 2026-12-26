import AppKit
import SwiftUI
import URLyBirdCore
import URLyBirdPlatform

/// The window you get when you open URLy Bird: open a link somewhere, look
/// back at recent links, and get to settings.
struct MainView: View {
    let model: AppModel
    @State private var text = ""
    @State private var search = ""
    @State private var isDefault = DefaultBrowser.isDefault()
    @FocusState private var linkFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            banners
            opener
            Divider()
            recents
        }
        .padding(20)
        .frame(minWidth: 480, minHeight: 480)
        .onAppear { linkFocused = true }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            isDefault = DefaultBrowser.isDefault()
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text("URLy Bird").font(.title2.bold())
                if let hotkey = model.activeHotkey {
                    Text("Palette anywhere: \(hotkey.display)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button {
                model.showSettings()
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
        }
    }

    @ViewBuilder
    private var banners: some View {
        if !isDefault {
            Banner(systemImage: "exclamationmark.circle", tint: .orange,
                   text: "URLy Bird only sees links you click once it's your default browser.") {
                Button("Make Default") {
                    Task {
                        try? await DefaultBrowser.makeDefault()
                        isDefault = DefaultBrowser.isDefault()
                    }
                }
            }
        }
        if let error = model.configStore.loadError {
            Banner(systemImage: "xmark.octagon", tint: .red, text: "Config error, using the last good version: \(error)") {
                Button("Reveal") { NSWorkspace.shared.activateFileViewerSelecting([model.configStore.fileURL]) }
            }
        }
        if let error = model.hotkeyError {
            Banner(systemImage: "keyboard", tint: .orange, text: error) {
                Button("Settings") { model.showSettings() }
            }
        }
    }

    // MARK: Open a link

    private var typedURL: URL? { URLInput.typed(text) }

    private var preview: (refined: URL, preselected: Target?)? {
        guard let url = typedURL else { return nil }
        let (refined, decision) = Router.decide(LinkRequest(url: url, mode: .palette), config: model.config, catalog: model.catalog)
        if case .pick(let p) = decision { return (refined, p) }
        if case .open(let t) = decision { return (refined, t) }
        return (refined, nil)
    }

    private var opener: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Open a link").font(.headline)
            HStack {
                TextField("Paste or type a link", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .focused($linkFocused)
                    .onSubmit(openDefault)
                Button("Paste") {
                    if let s = NSPasteboard.general.string(forType: .string) { text = s.trimmingCharacters(in: .whitespacesAndNewlines) }
                }
            }
            if let preview {
                if preview.refined.absoluteString != typedURL?.absoluteString {
                    Label(preview.refined.absoluteString, systemImage: "sparkles")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help("Cleaned link")
                }
                targetGrid(refined: preview.refined, preselected: preview.preselected)
            } else if !text.isEmpty {
                Text("That doesn't look like a web link.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func targetGrid(refined: URL, preselected: Target?) -> some View {
        let items = model.picker.visibleItems()
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items) { item in
                let isRule = item.target == preselected
                Button {
                    open(item.target, refined: refined)
                } label: {
                    HStack(spacing: 6) {
                        if let icon = model.icon(forApp: item.target.app) {
                            Image(nsImage: icon).resizable().frame(width: 18, height: 18)
                        }
                        Text(item.label).lineLimit(1)
                        Spacer(minLength: 0)
                        if isRule { Text("⏎").font(.caption).foregroundStyle(.secondary) }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(isRule ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.08),
                                in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help(isRule ? "A rule picks this one; ⏎ opens it" : item.label)
            }
        }
    }

    /// ⏎ opens the rule's target, or the first one.
    private func openDefault() {
        guard let preview else { return }
        guard let target = preview.preselected ?? model.picker.visibleItems().first?.target else { return }
        open(target, refined: preview.refined)
    }

    private func open(_ target: Target, refined: URL) {
        guard let url = typedURL else { return }
        let request = LinkRequest(url: url, mode: .palette)
        Task { await model.open(target, url: refined, request: request) }
        text = ""
    }

    // MARK: Recent

    private var recents: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Recent").font(.headline)
                Spacer()
                TextField("Search", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 180)
                Button("Clear") { model.historyStore.clear() }
                    .disabled(model.historyStore.history.entries.isEmpty)
            }
            let entries = model.historyStore.history.search(search, max: 100)
            if entries.isEmpty {
                Text(emptyText)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(entries) { entry in
                    RecentRow(model: model, entry: entry)
                }
                .listStyle(.inset)
            }
        }
    }

    private var emptyText: String {
        if model.config.historyLimit == 0 { return "History is off. Turn it on in Settings → Links." }
        if !search.isEmpty { return "No recent link matches \"\(search)\"." }
        return "Links you open show up here."
    }
}

private struct RecentRow: View {
    let model: AppModel
    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let icon = model.icon(forApp: entry.sourceApp) {
                    Image(nsImage: icon).resizable()
                } else {
                    Image(systemName: "link").foregroundStyle(.secondary)
                }
            }
            .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(LinkFormat.title(entry.refined)).lineLimit(1).truncationMode(.middle)
                Text("\(targetLabel) · \(entry.date.formatted(.relative(presentation: .named)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Open in...") { model.reopen(entry) }
                .buttonStyle(.borderless)
            Button {
                LinkFormat.copy(entry.refined)
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .buttonStyle(.borderless)
            .help("Copy link")
        }
        .padding(.vertical, 2)
        .contextMenu {
            Button("Open in...") { model.reopen(entry) }
            Button("Copy Link") { LinkFormat.copy(entry.refined) }
            if entry.original != entry.refined {
                Button("Copy Original Link") { LinkFormat.copy(entry.original) }
            }
        }
    }

    private var targetLabel: String {
        guard let id = entry.target else { return "Not opened" }
        return model.catalog.first { $0.id == id }?.label ?? id
    }
}

private struct Banner<Action: View>: View {
    let systemImage: String
    let tint: Color
    let text: String
    @ViewBuilder let action: Action

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage).foregroundStyle(tint)
            Text(text).fixedSize(horizontal: false, vertical: true)
            Spacer()
            action
        }
        .padding(10)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

extension Hotkey {
    /// "⌥⌘L"
    var display: String {
        let order: [Modifier] = [.control, .option, .shift, .command]
        return order.filter(modifiers.contains).map(GeneralTab.symbol).joined() + key.uppercased()
    }
}
