// Packages the original artwork into resources/AppIcon.icns and docs/icon.png.
// Usage: swift scripts/make-icon.swift [repository-root]
// Keep IconSource.png unchanged so the supplied colors and texture are preserved.
import AppKit
import SwiftUI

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
    // Fit the approved tile to the macOS icon grid. The source includes a
    // blue preview backdrop, so clip just inside the tile's continuous corners.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let mask = RoundedRectangle(cornerRadius: 216, style: .continuous)
    let context = NSGraphicsContext.current!.cgContext
    context.addPath(mask.path(in: tile).cgPath)
    context.clip()
    context.interpolationQuality = .high
    // Source coordinates are in points from the lower left.
    artwork.draw(in: tile, from: CGRect(x: 120, y: 132, width: 1008, height: 1008),
                 operation: .copy, fraction: 1)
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
