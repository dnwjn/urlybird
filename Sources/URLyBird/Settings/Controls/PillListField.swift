import AppKit
import SwiftUI
import URLyBirdCore

/// A list of short values as pills. Type and press ⏎, comma or space to add
/// (pasting "si, ref" adds both); ⌫ in the empty field selects the last pill,
/// a second ⌫ removes it. Saves only when a pill is added or removed.
struct PillListField: View {
    let title: String
    let prompt: String
    @Binding var values: [String]
    var normalize: (String) -> String = { $0.trimmingCharacters(in: .whitespacesAndNewlines) }

    @State private var text = ""
    @State private var selected: String?
    @State private var flashing: String?
    @State private var listener = KeyListener()
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
            FlowLayout(spacing: 5) {
                ForEach(values, id: \.self) { value in
                    Pill(value: value, selected: selected == value, flashing: flashing == value) { remove(value) }
                }
                TextField("", text: $text, prompt: Text(values.isEmpty ? prompt : "Add"))
                    .textFieldStyle(.plain)
                    .frame(minWidth: 90)
                    .focused($focused)
                    .onSubmit(commit)
                    .onChange(of: text) { _, new in
                        if new.contains(where: { $0 == "," || $0.isWhitespace }) { commit() }
                    }
            }
            .padding(6)
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            .fieldWell(active: focused)
        }
        .onChange(of: focused) { _, isFocused in
            if isFocused { listen() } else {
                listener.stop()
                selected = nil
                commit()
            }
        }
        .onDisappear { listener.stop() }
    }

    /// ⌫ in an empty field works on the pills; any other key clears the selection.
    private func listen() {
        listener.start { event in
            guard case .key(let code, _, _) = event else { return false }
            if code == KeyListener.delete || code == KeyListener.forwardDelete, text.isEmpty {
                if let selected { remove(selected) } else { selected = values.last }
                return true
            }
            selected = nil
            return false
        }
    }

    private func commit() {
        let result = ListInput.add(text, to: values, normalize: normalize)
        text = ""
        if result.values != values { values = result.values }
        if let duplicate = result.duplicate { flash(duplicate) }
    }

    private func remove(_ value: String) {
        values.removeAll { $0 == value }
        if selected == value { selected = nil }
    }

    private func flash(_ value: String) {
        withAnimation(.easeOut(duration: 0.15)) { flashing = value }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            withAnimation(.easeIn(duration: 0.3)) { if flashing == value { flashing = nil } }
        }
    }
}

private struct Pill: View {
    let value: String
    let selected: Bool
    let flashing: Bool
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 3) {
            Text(value).lineLimit(1)
            Button(action: remove) { Image(systemName: "xmark").font(.system(size: 8, weight: .bold)) }
                .buttonStyle(.borderless)
                .foregroundStyle(selected ? .white : .secondary)
                .help("Remove \(value)")
        }
        .font(.callout)
        .foregroundStyle(selected ? .white : .primary)
        .padding(.leading, 8)
        .padding(.trailing, 5)
        .padding(.vertical, 2)
        .background(Capsule().fill(selected ? Color.accentColor : flashing ? ControlStyle.note.opacity(0.35) : Color.primary.opacity(0.08)))
        .overlay(Capsule().strokeBorder(ControlStyle.edge))
    }
}

/// Lays children out in rows, wrapping when a row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map { $0.width }.max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for (index, size) in row.items {
                // The last item (the text field) takes the rest of its row.
                let isField = index == subviews.count - 1
                let width = isField ? max(size.width, bounds.maxX - x) : size.width
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(width: width, height: size.height))
                x += width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var items: [(Int, CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].items.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if extra > width, !rows[rows.count - 1].items.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.items.append((index, size))
            rows[rows.count - 1] = row
        }
        return rows
    }
}
