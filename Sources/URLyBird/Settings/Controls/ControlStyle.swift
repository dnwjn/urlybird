import AppKit
import SwiftUI
import URLyBirdCore

/// The shared look of the Settings controls: keycaps, pills and inline fields.
enum ControlStyle {
    static let radius: CGFloat = 6
    static let keycapFont = Font.system(.body, design: .rounded).weight(.medium)
    /// Something worth knowing, not wrong: a refused key, a letter moved.
    static let note = Color.orange
    static let error = Color.red
    static let ring = Color.accentColor
    static let edge = Color.primary.opacity(0.12)
}

/// One key, drawn like a key on the keyboard.
struct Keycap: View {
    let label: String
    var dimmed = false
    /// A fixed size, for keycaps that must line up (the target letters).
    var size: CGSize?

    var body: some View {
        Text(label)
            .font(ControlStyle.keycapFont)
            .foregroundStyle(dimmed ? .secondary : .primary)
            .frame(minWidth: size == nil ? 22 : nil, minHeight: size == nil ? 22 : nil)
            .padding(.horizontal, size == nil ? 4 : 0)
            .frame(width: size?.width, height: size?.height)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color(nsColor: .controlColor))
                    .shadow(color: .black.opacity(0.2), radius: 0, y: 1)
            )
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(ControlStyle.edge))
    }
}

/// The well a control sits in: an edge on hover, an accent ring while active.
struct FieldWell: ViewModifier {
    var active: Bool
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: ControlStyle.radius).fill(Color(nsColor: .textBackgroundColor)))
            .overlay(
                RoundedRectangle(cornerRadius: ControlStyle.radius)
                    .strokeBorder(active ? ControlStyle.ring : ControlStyle.edge.opacity(hovering ? 2.5 : 1), lineWidth: active ? 2 : 1)
            )
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: active)
    }
}

extension View {
    func fieldWell(active: Bool) -> some View { modifier(FieldWell(active: active)) }

    /// Shakes sideways each time `trigger` goes up by one.
    func shake(_ trigger: CGFloat) -> some View { modifier(Shake(amount: trigger)) }
}

private struct Shake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 5 * sin(amount * .pi * 6), y: 0))
    }
}

/// Runs the shake animation for `shake(_:)`.
@MainActor func shakeNow(_ trigger: inout CGFloat) {
    withAnimation(.linear(duration: 0.35)) { trigger += 1 }
}
