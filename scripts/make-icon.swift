// Packages the original artwork into resources/AppIcon.icns and docs/icon.png.
// Usage: swift scripts/make-icon.swift [repository-root]
// Keep IconSource.png unchanged so the supplied colors and texture are preserved.
import AppKit

let canvas: CGFloat = 1024
let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let source = root.appendingPathComponent("resources/IconSource.png")
guard let artwork = NSImage(contentsOf: source) else {
    FileHandle.standardError.write("Cannot read icon artwork at \(source.path)\n".data(using: .utf8)!)
    exit(1)
}

func renderPNG(size: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    rep.size = NSSize(width: canvas, height: canvas)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    // Fit the fan tile to the macOS grid, excluding the gray preview backdrop.
    // AppKit measures the source rectangle from the lower left.
    let scale = artwork.size.width / 1254
    let sourceRect = CGRect(x: 119, y: 133, width: 987, height: 983)
        .applying(CGAffineTransform(scaleX: scale, y: scale))
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let outline = NSBezierPath(roundedRect: tile, xRadius: 214, yRadius: 214)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.shadowBlurRadius = 24
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.18)
    shadow.set()
    NSColor.white.setFill()
    outline.fill()
    NSGraphicsContext.restoreGraphicsState()

    outline.addClip()
    NSGraphicsContext.current?.imageInterpolation = .high
    artwork.draw(in: tile, from: sourceRect, operation: .copy, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let iconset = fm.temporaryDirectory.appendingPathComponent("AppIcon-\(UUID().uuidString).iconset")
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: iconset) }

// Every size iconutil expects, each rendered directly at its pixel size.
for points in [16, 32, 128, 256, 512] {
    try renderPNG(size: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try renderPNG(size: points * 2).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
// PNG copy shown in the README; 512px stays sharp at retina display sizes.
let readmeIcon = root.appendingPathComponent("docs/icon.png")
try fm.createDirectory(at: readmeIcon.deletingLastPathComponent(), withIntermediateDirectories: true)
try renderPNG(size: 512).write(to: readmeIcon)

let output = root.appendingPathComponent("resources/AppIcon.icns")
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else {
    FileHandle.standardError.write("iconutil failed\n".data(using: .utf8)!)
    exit(1)
}
print("Wrote \(output.path) and \(readmeIcon.path)")
