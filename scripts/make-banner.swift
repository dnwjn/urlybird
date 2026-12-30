// Renders the README banner (docs/images/banner.png) and the GitHub social
// preview (docs/images/social-preview.png): the app icon and name on the
// icon's dawn gradient, with a dotted flight trail behind the bird.
// Uses Resources/AppIcon.icns, so run scripts/make-icon.swift first after
// changing the icon.
// Run: swift scripts/make-banner.swift
import AppKit

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

let dawnTop = NSColor(srgbRed: 1.00, green: 0.70, blue: 0.28, alpha: 1)
let dawnBottom = NSColor(srgbRed: 1.00, green: 0.37, blue: 0.38, alpha: 1)
let dusk = NSColor(srgbRed: 0.93, green: 0.27, blue: 0.42, alpha: 1)

let tagline = "Every link, tidied up and opened in the right browser, profile, container or space."

guard let icon = NSImage(contentsOf: root.appending(path: "Resources/AppIcon.icns")) else {
    fatalError("Resources/AppIcon.icns not found: run swift scripts/make-icon.swift")
}

func roundedFont(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
    return NSFont(descriptor: descriptor, size: size) ?? base
}

/// One layout for both images, in points; `scale` sets the pixel density.
struct Layout {
    var width: CGFloat
    var height: CGFloat
    var iconSize: CGFloat
    var titleSize: CGFloat
    var taglineSize: CGFloat
    var taglineWidth: CGFloat
}

func render(_ layout: Layout, scale: CGFloat) -> Data {
    let (w, h) = (layout.width, layout.height)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale), bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    rep.size = NSSize(width: w, height: h)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.imageInterpolation = .high
    let bounds = NSRect(x: 0, y: 0, width: w, height: h)

    // Sky: the icon's dawn, deepening to the right.
    NSGradient(colors: [dawnTop, dawnBottom, dusk], atLocations: [0, 0.6, 1], colorSpace: .sRGB)!
        .draw(in: bounds, angle: -18)

    // Content block: icon, then title and tagline, centered as a whole.
    let gapIconText = layout.iconSize * 0.22
    let title = NSAttributedString(string: "URLy Bird", attributes: [
        .font: roundedFont(layout.titleSize, .bold),
        .foregroundColor: NSColor.white,
        .kern: -layout.titleSize * 0.01,
    ])
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineSpacing = layout.taglineSize * 0.18
    let sub = NSAttributedString(string: tagline, attributes: [
        .font: roundedFont(layout.taglineSize, .medium),
        .foregroundColor: NSColor.white.withAlphaComponent(0.92),
        .paragraphStyle: paragraph,
    ])
    let titleSize = title.size()
    let subRect = sub.boundingRect(with: NSSize(width: layout.taglineWidth, height: .greatestFiniteMagnitude),
                                   options: [.usesLineFragmentOrigin, .usesFontLeading])
    let textWidth = max(titleSize.width, subRect.width)
    let blockWidth = layout.iconSize + gapIconText + textWidth
    let left = (w - blockWidth) / 2
    let iconRect = NSRect(x: left, y: (h - layout.iconSize) / 2, width: layout.iconSize, height: layout.iconSize)
    let iconCenter = NSPoint(x: iconRect.midX, y: iconRect.midY)

    // Sun: a warm glow and faint rings rising behind the icon.
    let glowRadius = h * 0.95
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.42), NSColor.white.withAlphaComponent(0.0)])!
        .draw(fromCenter: iconCenter, radius: 0, toCenter: iconCenter, radius: glowRadius, options: [])
    NSColor.white.withAlphaComponent(0.10).setStroke()
    for (i, r) in [0.62, 0.86, 1.14, 1.48].enumerated() {
        let radius = layout.iconSize * r
        let ring = NSBezierPath(ovalIn: NSRect(x: iconCenter.x - radius, y: iconCenter.y - radius, width: radius * 2, height: radius * 2))
        ring.lineWidth = max(1.5, layout.iconSize * 0.012) * (i == 0 ? 1.4 : 1)
        ring.stroke()
    }

    // Soft hills along the bottom for depth.
    for (i, alpha) in [0.10, 0.07].enumerated() {
        let hill = NSBezierPath()
        let base = h * (i == 0 ? 0.16 : 0.26)
        hill.move(to: NSPoint(x: 0, y: 0))
        hill.line(to: NSPoint(x: 0, y: base))
        hill.curve(to: NSPoint(x: w, y: base * 0.7),
                   controlPoint1: NSPoint(x: w * (i == 0 ? 0.35 : 0.55), y: base * 2.1),
                   controlPoint2: NSPoint(x: w * (i == 0 ? 0.7 : 0.8), y: base * -0.2))
        hill.line(to: NSPoint(x: w, y: 0))
        hill.close()
        NSColor.white.withAlphaComponent(alpha).setFill()
        hill.fill()
    }

    // Flight trail: the way the bird came, swooping up from the lower left into
    // the icon and fading out behind it.
    let unit = layout.iconSize / 100
    let from = NSPoint(x: iconRect.minX - 150 * unit, y: iconRect.minY - 30 * unit)
    let to = iconCenter
    let c1 = NSPoint(x: from.x + 70 * unit, y: from.y - 25 * unit)
    let c2 = NSPoint(x: to.x - 75 * unit, y: to.y - 70 * unit)
    func point(_ t: CGFloat) -> NSPoint {
        let u = 1 - t
        let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
        return NSPoint(x: a * from.x + b * c1.x + c * c2.x + d * to.x,
                       y: a * from.y + b * c1.y + c * c2.y + d * to.y)
    }
    let dots = 26
    for i in 0..<dots {
        let t = CGFloat(i) / CGFloat(dots - 1)
        let p = point(t)
        let r = (0.9 + 1.4 * t) * unit
        NSColor.white.withAlphaComponent(0.08 + 0.62 * t).setFill()
        NSBezierPath(ovalIn: NSRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)).fill()
    }

    // Icon with a soft shadow.
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(srgbRed: 0.55, green: 0.12, blue: 0.18, alpha: 0.35)
    shadow.shadowOffset = NSSize(width: 0, height: -layout.iconSize * 0.05)
    shadow.shadowBlurRadius = layout.iconSize * 0.12
    shadow.set()
    icon.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()

    // A soft rim on the icon's squircle (824/1024 body, 185/1024 corners, as in
    // make-icon.swift), so its gradient doesn't melt into the sky.
    let s = layout.iconSize / 1024
    let rim = NSBezierPath(roundedRect: NSRect(x: iconRect.minX + 100 * s, y: iconRect.minY + 100 * s, width: 824 * s, height: 824 * s),
                           xRadius: 185 * s, yRadius: 185 * s)
    rim.lineWidth = max(2, 10 * s)
    NSColor.white.withAlphaComponent(0.55).setStroke()
    rim.stroke()

    // Title and tagline, with a faint shadow so white stays readable on orange.
    NSGraphicsContext.saveGraphicsState()
    let textShadow = NSShadow()
    textShadow.shadowColor = NSColor(srgbRed: 0.6, green: 0.15, blue: 0.1, alpha: 0.25)
    textShadow.shadowOffset = NSSize(width: 0, height: -2)
    textShadow.shadowBlurRadius = 8
    textShadow.set()
    let textLeft = iconRect.maxX + gapIconText
    let gapLines = layout.titleSize * 0.12
    let textHeight = titleSize.height + gapLines + subRect.height
    let textBottom = (h - textHeight) / 2
    sub.draw(with: NSRect(x: textLeft, y: textBottom, width: layout.taglineWidth, height: subRect.height),
             options: [.usesLineFragmentOrigin, .usesFontLeading])
    title.draw(at: NSPoint(x: textLeft, y: textBottom + subRect.height + gapLines))
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let images = root.appending(path: "docs/images")
try! FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)

// README banner: 1280×400 points at 2x.
let banner = Layout(width: 1280, height: 400, iconSize: 220, titleSize: 92, taglineSize: 28, taglineWidth: 640)
try! render(banner, scale: 2).write(to: images.appending(path: "banner.png"))

// GitHub social preview: exactly 1280×640 pixels.
let social = Layout(width: 1280, height: 640, iconSize: 260, titleSize: 104, taglineSize: 32, taglineWidth: 660)
try! render(social, scale: 1).write(to: images.appending(path: "social-preview.png"))

print("Wrote docs/images/banner.png and docs/images/social-preview.png")
