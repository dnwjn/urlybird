import AppKit

/// Our own bird carrying a link, as a template image for the menu bar, the
/// picker and the palette. Drawn by `scripts/make-icon.swift` from the same
/// shapes as the app icon. (SF Symbols may not be used as an app's logo.)
@MainActor
enum BirdGlyph {
    /// Bold chain, for 18 points and below (menu bar, picker header).
    private static let small: NSImage? = Bundle.main.image(forResource: "BirdGlyph")
    /// The icon's thinner chain, for larger sizes (palette), so it isn't too heavy there.
    private static let large: NSImage? = Bundle.main.image(forResource: "BirdGlyph-Large")

    /// A `size`-point square image that macOS tints like a symbol. Without the
    /// app bundle (a plain `swift run`) it falls back to a link symbol.
    static func image(size: CGFloat) -> NSImage {
        let source = size > 18 ? large : small
        let image = source?.copy() as? NSImage
            ?? NSImage(systemSymbolName: "link", accessibilityDescription: nil)
            ?? NSImage()
        image.size = NSSize(width: size, height: size)
        image.isTemplate = true
        image.accessibilityDescription = "URLy Bird"
        return image
    }
}
