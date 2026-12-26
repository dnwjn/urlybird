import SwiftUI
import URLyBirdCore

struct TargetsTab: View {
    let model: AppModel
    @State private var items: [CatalogItem] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Drag to reorder. The first nine visible targets get the shortcuts 1–9; give a target a letter to pin it. Double-click a name to rename it.")
                .font(.callout)
                .foregroundStyle(.secondary)
            List {
                ForEach($items) { $item in
                    TargetRow(
                        item: $item,
                        icon: model.icon(forApp: item.target.app),
                        defaultName: model.defaultLabel(for: item.target),
                        setKey: { setKey($0, for: item.id) }
                    ) {
                        items.removeAll { $0.id == item.id }
                        model.saveTargets(items)
                    }
                }
                .onMove { from, to in
                    items.move(fromOffsets: from, toOffset: to)
                    model.saveTargets(items)
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            .onChange(of: items) { old, new in
                // Row edits (label, visibility, letter); moves/removals save themselves.
                if old.map(\.id) == new.map(\.id), old != new { model.saveTargets(new) }
            }
            HStack {
                Button("Rescan Browsers") {
                    model.rescan()
                    items = model.catalog
                }
                Spacer()
                Text("\(items.filter { !$0.hidden && $0.available }.count) shown in the picker")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .onAppear { items = model.catalog }
        .onChange(of: model.config.targets) { items = model.catalog }
    }

    /// Gives the letter to this target; a target that had it loses it.
    /// Returns a note naming that target.
    private func setKey(_ letter: String?, for id: String) -> String? {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return nil }
        let claim = PickerShortcuts.claim(letter, at: index, in: items.map(\.hotkey))
        for i in items.indices { items[i].hotkey = claim.keys[i] }
        return claim.takenFrom.map { "Taken from \(items[$0].label)" }
    }
}

private struct TargetRow: View {
    @Binding var item: CatalogItem
    let icon: NSImage?
    let defaultName: String
    let setKey: (String?) -> String?
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: Binding(get: { !item.hidden }, set: { item.hidden = !$0 }))
                .labelsHidden()
                .help("Show in the picker")
            if let icon {
                Image(nsImage: icon).resizable().frame(width: 20, height: 20)
            } else {
                Image(systemName: "questionmark.app.dashed").frame(width: 20, height: 20)
            }
            InlineNameField(name: item.label, defaultName: defaultName) { item.label = $0 }
            Spacer(minLength: 8)
            if !item.available {
                Text("Not on this Mac").font(.caption).foregroundStyle(.secondary)
                Button(role: .destructive, action: remove) { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .help("Remove from the list")
            }
            KeyCapField(letter: item.hotkey, onChange: setKey)
        }
        .opacity(item.available ? 1 : 0.5)
    }
}
