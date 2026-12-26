import AppKit
import SwiftUI
import URLyBirdCore
import URLyBirdPlatform

struct GeneralTab: View {
    let model: AppModel
    @State private var isDefault = DefaultBrowser.isDefault()
    @State private var launchAtLogin = LoginItem.isEnabled
    @State private var message: String?
    /// The shortcut being edited while it isn't valid yet (e.g. ⌘ turned off
    /// before ⌃ is turned on). Nil when the buttons show the saved shortcut.
    @State private var hotkeyDraft: Hotkey?

    var body: some View {
        Form {
            Section {
                HStack {
                    if isDefault {
                        Label("URLy Bird is your default browser", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Text("URLy Bird only sees links when it's the default browser.")
                        Spacer()
                        Button("Make Default Browser") {
                            Task {
                                try? await DefaultBrowser.makeDefault()
                                isDefault = DefaultBrowser.isDefault()
                            }
                        }
                    }
                }
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do { try LoginItem.set(on) } catch {
                            message = "Couldn't change the login item: \(error.localizedDescription)"
                            launchAtLogin = LoginItem.isEnabled
                        }
                    }
            }

            Section("Menu bar") {
                Toggle("Show URLy Bird in the menu bar", isOn: model.binding(\.showMenuBarItem))
                Text("When it's hidden, open URLy Bird from Applications or Spotlight to get to this window.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Command palette") {
                HStack {
                    Text("Shortcut")
                    Spacer()
                    ForEach(Modifier.allCases, id: \.self) { m in
                        Toggle(Self.symbol(m), isOn: modifierBinding(m)).toggleStyle(.button)
                    }
                    TextField("", text: keyBinding).frame(width: 36).multilineTextAlignment(.center)
                }
                if let problem = hotkeyDraft?.problem {
                    Text("\(problem) Until then \(model.config.paletteHotkey.display) keeps working.")
                        .font(.caption).foregroundStyle(.secondary)
                } else if let error = model.hotkeyError {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
            }
            .onChange(of: model.config.paletteHotkey) { hotkeyDraft = nil } // edited elsewhere, e.g. in config.json

            Section("Config file") {
                HStack {
                    Text(model.configStore.fileURL.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                    Spacer()
                    Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([model.configStore.fileURL]) }
                }
                Text("Managed with chezmoi? Run `chezmoi re-add` after changing settings here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let error = model.configStore.loadError {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
            }

            Section("Zen spaces") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("To open links in a specific Zen space:")
                    Text("1. Give each space a default container (space settings in Zen).")
                    Text("2. Turn on \"Switch to workspace where container is set as default when opening container tabs\".")
                    HStack(spacing: 4) {
                        Text("3. Install")
                        Link("Open external links in a container", destination: URL(string: "https://addons.mozilla.org/firefox/addon/open-url-in-container/")!)
                    }
                    Text("4. If Zen asks which app opens ext+container links, pick the add-on and tick \"Always\".")
                }
                .font(.callout)
            }

            if let message {
                Text(message).font(.caption).foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .onAppear { isDefault = DefaultBrowser.isDefault() }
    }

    private var keyBinding: Binding<String> {
        Binding(
            get: { shownHotkey.key.uppercased() },
            set: { text in
                guard let c = text.lowercased().last else { return }
                var hotkey = shownHotkey
                hotkey.key = String(c)
                apply(hotkey)
            }
        )
    }

    private func modifierBinding(_ m: Modifier) -> Binding<Bool> {
        Binding(
            get: { shownHotkey.modifiers.contains(m) },
            set: { on in
                var hotkey = shownHotkey
                var mods = hotkey.modifiers.filter { $0 != m }
                if on { mods.append(m) }
                hotkey.modifiers = Modifier.allCases.filter(mods.contains)
                apply(hotkey)
            }
        )
    }

    private var shownHotkey: Hotkey { hotkeyDraft ?? model.config.paletteHotkey }

    /// Saves the shortcut once it's valid; until then keep it as a draft, so
    /// any combination can be reached one button at a time.
    private func apply(_ hotkey: Hotkey) {
        guard hotkey.problem == nil else {
            hotkeyDraft = hotkey
            return
        }
        hotkeyDraft = nil
        try? model.configStore.update { $0.paletteHotkey = hotkey }
    }

    nonisolated static func symbol(_ m: Modifier) -> String {
        switch m {
        case .command: "⌘"
        case .option: "⌥"
        case .control: "⌃"
        case .shift: "⇧"
        }
    }
}
