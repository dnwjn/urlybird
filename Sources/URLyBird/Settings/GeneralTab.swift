import AppKit
import SwiftUI
import URLyBirdCore
import URLyBirdPlatform

struct GeneralTab: View {
    let model: AppModel
    @State private var isDefault = DefaultBrowser.isDefault()
    @State private var launchAtLogin = LoginItem.isEnabled
    @State private var message: String?
    @State private var autoCheck = false
    private let version = AppVersion(info: Bundle.main.infoDictionary ?? [:])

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
                LabeledContent("Shortcut") {
                    ShortcutRecorder(hotkey: model.config.paletteHotkey, onRecording: model.pausePaletteHotkey) { hotkey in
                        try? model.configStore.update { $0.paletteHotkey = hotkey }
                    }
                }
                if let error = model.hotkeyError {
                    Text(error).font(.caption).foregroundStyle(ControlStyle.error)
                }
            }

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

            Section("Updates") {
                HStack {
                    Toggle("Check for updates automatically", isOn: $autoCheck)
                        .onChange(of: autoCheck) { _, on in model.updater.automaticallyChecks = on }
                    Spacer()
                    Button("Check Now") { model.updater.checkForUpdates() }
                }
                Text("When it's off, URLy Bird only goes online when you check yourself.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack(spacing: 4) {
                    Text("Version \(version.display)")
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    if let page = version.releasePage {
                        Text("·").foregroundStyle(.secondary)
                        // Routed like a clicked link: URLy Bird is usually the default browser.
                        Button("What's new") { model.handle(LinkRequest(url: page, mode: .click)) }
                            .buttonStyle(.link)
                    }
                }
                .font(.caption)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            isDefault = DefaultBrowser.isDefault()
            autoCheck = model.updater.automaticallyChecks
        }
    }
}
