import AppKit
import SwiftUI

/// A removable value in a rounded capsule, optionally with an app icon.
struct Pill: View {
    let value: String
    var icon: NSImage?
    var selected = false
    var flashing = false
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(nsImage: icon).resizable().frame(width: 14, height: 14) }
            Text(value).lineLimit(1)
            Button(action: remove) { Image(systemName: "xmark").font(.system(size: 8, weight: .bold)) }
                .buttonStyle(.borderless)
                .foregroundStyle(selected ? .white : .secondary)
                .help("Remove \(value)")
        }
        .font(.callout)
        .foregroundStyle(selected ? .white : .primary)
        .padding(.leading, icon == nil ? 8 : 4)
        .padding(.trailing, 5)
        .padding(.vertical, 2)
        .background(Capsule().fill(selected ? Color.accentColor : flashing ? ControlStyle.note.opacity(0.35) : Color.primary.opacity(0.08)))
        .overlay(Capsule().strokeBorder(ControlStyle.edge))
    }
}
