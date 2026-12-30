import SwiftUI
import URLyBirdCore

struct PickerView: View {
    @Bindable var state: PickerModel
    let controller: PickerController
    @FocusState private var fieldFocused: Bool

    private static let rowHeight: CGFloat = 34
    private static let paletteRows = 8

    var body: some View {
        VStack(spacing: 0) {
            if state.mode == .palette { paletteField } else { header }
            if let error = state.error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)
            }
            Divider()
            list
            Divider()
            footer
        }
        .frame(width: state.mode == .palette ? 480 : 360)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.08)))
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            if let icon = state.sourceIcon {
                Image(nsImage: icon).resizable().frame(width: 16, height: 16)
            } else {
                Image(nsImage: BirdGlyph.image(size: 16)).renderingMode(.template).foregroundStyle(.secondary)
            }
            Text(state.displayURL)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var paletteField: some View {
        HStack(spacing: 10) {
            Image(nsImage: BirdGlyph.image(size: 22)).renderingMode(.template).foregroundStyle(.tint)
            TextField("Paste a link or search recent links", text: $state.text)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($fieldFocused)
                .onChange(of: state.text) { controller.textChanged() }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .onAppear { fieldFocused = true }
    }

    // MARK: List

    @ViewBuilder
    private var list: some View {
        let rows = VStack(spacing: 2) {
            if state.showsHistory {
                if state.historyResults.isEmpty {
                    Text(state.text.isEmpty ? "No recent links yet" : "No matching links")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: Self.rowHeight)
                }
                ForEach(Array(state.historyResults.enumerated()), id: \.element.id) { index, entry in
                    historyRow(entry, index: index)
                }
            } else {
                ForEach(Array(state.items.enumerated()), id: \.element.id) { index, item in
                    targetRow(item, index: index)
                }
            }
        }
        .padding(6)

        if state.mode == .palette {
            ScrollView { rows }
                .frame(height: CGFloat(Self.paletteRows) * (Self.rowHeight + 2) + 12)
        } else {
            rows
        }
    }

    private func targetRow(_ item: CatalogItem, index: Int) -> some View {
        HStack(spacing: 10) {
            ShortcutBadge(key: state.shortcuts[safe: index] ?? nil, command: state.mode == .palette)
            if let icon = controller.icon(for: item) {
                Image(nsImage: icon).resizable().frame(width: 20, height: 20)
            }
            Text(item.label).lineLimit(1)
            Spacer(minLength: 0)
            if state.preselected == item.target {
                Text("rule")
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.tint.opacity(0.18)))
                    .foregroundStyle(.tint)
            }
        }
        .rowStyle(selected: index == state.selection, height: Self.rowHeight)
        .onTapGesture { controller.open(index, always: NSEvent.modifierFlags.contains(.shift)) }
        .onHover { if $0 { state.selection = index } }
    }

    private func historyRow(_ entry: HistoryEntry, index: Int) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "clock.arrow.circlepath").foregroundStyle(.secondary).frame(width: 20)
            Text(entry.refined.absoluteString.replacingOccurrences(of: "https://", with: ""))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            Text(entry.date, format: .relative(presentation: .named))
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .rowStyle(selected: index == state.selection, height: Self.rowHeight)
        .onTapGesture { controller.pickHistory(index) }
        .onHover { if $0 { state.selection = index } }
    }

    private var footer: some View {
        Text(footerText)
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
    }

    private var footerText: String {
        switch state.mode {
        case .picker: "1–9 open · ⇧ always here · ⌘C copy · esc"
        case .palette: state.showsHistory ? "↑↓ choose · ⏎ use link · esc" : "⏎ open · ⌘1–9 pick · ⌘⇧ always here · esc"
        }
    }
}

private extension View {
    func rowStyle(selected: Bool, height: CGFloat) -> some View {
        padding(.horizontal, 8)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? AnyShapeStyle(.tint.opacity(0.22)) : AnyShapeStyle(.clear))
            )
            .contentShape(Rectangle())
    }
}

struct ShortcutBadge: View {
    let key: String?
    var command = false

    var body: some View {
        Text(key.map { (command ? "⌘" : "") + $0.uppercased() } ?? " ")
            .font(.system(.caption, design: .monospaced).weight(.semibold))
            .frame(minWidth: 20, minHeight: 20)
            .padding(.horizontal, command ? 3 : 0)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(.primary.opacity(key == nil ? 0 : 0.08)))
            .foregroundStyle(.secondary)
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
