// Renders the URLy Bird app icon (our own bird, carrying a chain link, on a
// dawn orange-to-pink squircle) into Resources/AppIcon.icns. No SF Symbols:
// Apple's license does not allow them in app icons.
// Run: swift scripts/make-icon.swift
// Preview PNGs only: ICON_PREVIEW_DIR=/some/dir swift scripts/make-icon.swift
import AppKit

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

let dawnTop = NSColor(srgbRed: 1.00, green: 0.70, blue: 0.28, alpha: 1)
let dawnBottom = NSColor(srgbRed: 1.00, green: 0.37, blue: 0.38, alpha: 1)
let eyeColor = NSColor(srgbRed: 1.00, green: 0.52, blue: 0.33, alpha: 1)

/// A path in the 1024-unit icon space, rotated by `degrees` around `center`.
func rotated(_ path: NSBezierPath, _ degrees: CGFloat, around center: NSPoint) -> NSBezierPath {
    var t = AffineTransform(translationByX: center.x, byY: center.y)
    t.rotate(byDegrees: degrees)
    t.translate(x: -center.x, y: -center.y)
    path.transform(using: t)
    return path
}

/// The bird's pieces, each filled white: body, head, raised wing, tail and beak.
func birdPaths() -> [NSBezierPath] {
    let body = rotated(NSBezierPath(ovalIn: NSRect(x: 320, y: 360, width: 310, height: 240)), 20, around: NSPoint(x: 475, y: 480))
    let head = NSBezierPath(ovalIn: NSRect(x: 530, y: 500, width: 165, height: 165))

    let beak = NSBezierPath()
    beak.move(to: NSPoint(x: 670, y: 625))
    beak.curve(to: NSPoint(x: 775, y: 585), controlPoint1: NSPoint(x: 720, y: 625), controlPoint2: NSPoint(x: 760, y: 605))
    beak.line(to: NSPoint(x: 680, y: 545))
    beak.close()

    let wing = NSBezierPath()
    wing.move(to: NSPoint(x: 390, y: 520))
    wing.curve(to: NSPoint(x: 300, y: 800), controlPoint1: NSPoint(x: 300, y: 590), controlPoint2: NSPoint(x: 270, y: 720))
    wing.curve(to: NSPoint(x: 560, y: 540), controlPoint1: NSPoint(x: 430, y: 810), controlPoint2: NSPoint(x: 545, y: 680))
    wing.close()

    let tail = NSBezierPath()
    tail.move(to: NSPoint(x: 380, y: 480))
    tail.curve(to: NSPoint(x: 215, y: 330), controlPoint1: NSPoint(x: 300, y: 450), controlPoint2: NSPoint(x: 230, y: 400))
    tail.curve(to: NSPoint(x: 420, y: 390), controlPoint1: NSPoint(x: 290, y: 310), controlPoint2: NSPoint(x: 370, y: 340))
    tail.close()

    return [body, head, beak, wing, tail]
}

/// Two overlapping chain links, held at the beak's tip and trailing back
/// under the bird, as they would in flight.
func linkPaths() -> [NSBezierPath] {
    func link(center: NSPoint) -> NSBezierPath {
        let rect = NSRect(x: center.x - 42, y: center.y - 85, width: 84, height: 170)
        return rotated(NSBezierPath(roundedRect: rect, xRadius: 42, yRadius: 42), -28, around: center)
    }
    return [link(center: NSPoint(x: 775, y: 505)), link(center: NSPoint(x: 723, y: 407))]
}

func render(_ pixels: Int) -> Data {
    let size = CGFloat(pixels)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let scale = AffineTransform(scale: size / 1024)
    (scale as NSAffineTransform).concat()

    // macOS icon grid: 824/1024 body with ~185/1024 corner radius.
    let squircle = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(colors: [dawnTop, dawnBottom])!.draw(in: squircle, angle: -60)

    let shadow = NSShadow()
    shadow.shadowColor = NSColor(white: 0, alpha: 0.18)
    shadow.shadowOffset = NSSize(width: 0, height: -12 * size / 1024)
    shadow.shadowBlurRadius = 24 * size / 1024
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    let cg = NSGraphicsContext.current!.cgContext
    cg.beginTransparencyLayer(auxiliaryInfo: nil)

    // Thicker links at small sizes, so they stay visible.
    let lineWidth: CGFloat = pixels <= 32 ? 44 : pixels <= 64 ? 36 : 30
    NSColor.white.setStroke()
    for link in linkPaths() {
        link.lineWidth = lineWidth
        link.stroke()
    }
    NSColor.white.setFill()
    for piece in birdPaths() { piece.fill() }
    cg.endTransparencyLayer()
    NSGraphicsContext.restoreGraphicsState()

    if pixels > 32 {
        eyeColor.setFill()
        NSBezierPath(ovalIn: NSRect(x: 618, y: 586, width: 32, height: 32)).fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

if let preview = ProcessInfo.processInfo.environment["ICON_PREVIEW_DIR"] {
    for pixels in [1024, 128, 32, 16] {
        try! render(pixels).write(to: URL(fileURLWithPath: preview).appending(path: "icon-\(pixels).png"))
    }
    print("Wrote previews to \(preview)")
    exit(0)
}

let iconset = root.appending(path: "Resources/AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try! render(points).write(to: iconset.appending(path: "icon_\(points)x\(points).png"))
    try! render(points * 2).write(to: iconset.appending(path: "icon_\(points)x\(points)@2x.png"))
}

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", root.appending(path: "Resources/AppIcon.icns").path]
try! task.run()
task.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
print(task.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "iconutil failed")
