import SwiftUI
import URLyBirdCore

struct TargetsTab: View {
    let model: AppModel
    @State private var items: [CatalogItem] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Drag to reorder. The first nine visible targets get the shortcuts 1–9; give a target a letter to pin it.")
                .font(.callout)
                .foregroundStyle(.secondary)
            List {
                ForEach($items) { $item in
                    TargetRow(item: $item, icon: model.icon(forApp: item.target.app)) {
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
}

private struct TargetRow: View {
    @Binding var item: CatalogItem
    let icon: NSImage?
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
            TextField("Label", text: $item.label)
                .textFieldStyle(.plain)
            if !item.available {
                Text("Not on this Mac").font(.caption).foregroundStyle(.secondary)
                Button(role: .destructive, action: remove) { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .help("Remove from the list")
            }
            TextField("key", text: Binding(
                get: { item.hotkey ?? "" },
                set: { text in
                    if text.isEmpty { item.hotkey = nil; return }
                    // Only a-z: digits are the automatic 1-9, so they'd be ignored in the picker.
                    if let letter = PickerShortcuts.letter(from: text) { item.hotkey = letter }
                }
            ))
            .frame(width: 36)
            .multilineTextAlignment(.center)
            .help("Optional letter shortcut in the picker (a-z; 1-9 are assigned automatically)")
        }
        .opacity(item.available ? 1 : 0.5)
    }
}
