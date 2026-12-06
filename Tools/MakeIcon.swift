import AppKit

// Usage: swift Tools/MakeIcon.swift OUTDIR CANDIDATE
// OUTDIR is created if missing. CANDIDATE is A, B or C.
// Writes OUTDIR/VisuaLLL.iconset/{icon_*.png} (sizes 16,32,128,256,512 at 1x and 2x)
// and OUTDIR/CANDIDATE.png (512px preview).

let args = CommandLine.arguments
guard args.count == 3, ["A", "B", "C"].contains(args[2]) else {
    FileHandle.standardError.write("usage: swift Tools/MakeIcon.swift OUTDIR A|B|C\n".data(using: .utf8)!)
    exit(64)
}
let cand = args[2]
let directory = URL(fileURLWithPath: args[1])
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
let iconset = directory.appendingPathComponent("VisuaLLL.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let tileColor = NSColor(calibratedRed: 0.075, green: 0.086, blue: 0.105, alpha: 1)
let mint = NSColor(calibratedRed: 0.47, green: 0.84, blue: 0.73, alpha: 1)
let edgeLight = NSColor.white.withAlphaComponent(0.23)

func render(_ pixels: Int, _ name: String) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = NSAffineTransform()
    scale.scale(by: CGFloat(pixels) / 1024)
    scale.concat()

    // tile: 892 of 1024, radius 198, soft shadow, thin light edge (mb-env geometry)
    let tile = NSBezierPath(roundedRect: NSRect(x: 66, y: 66, width: 892, height: 892), xRadius: 198, yRadius: 198)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
    shadow.shadowBlurRadius = 30
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.set()
    tileColor.setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    edgeLight.setStroke()
    tile.lineWidth = 3
    tile.stroke()

    // glyph — three candidates, all mint on dark tile
    if cand == "A" || cand == "B" {
        let symbolName = cand == "A" ? "rectangle.split.3x1.fill" : "checklist"
        guard let sized = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) else {
            fatalError("symbol not available: \(symbolName)")
        }
        let symbol = sized.withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [mint])) ?? sized
        let ratio = symbol.size.width / symbol.size.height
        let height: CGFloat = 600
        symbol.draw(in: NSRect(x: (1024 - height * ratio) / 2, y: (1024 - height) / 2, width: height * ratio, height: height))
    } else {
        // C: three hand-drawn vertical strokes, "lll"
        let barW: CGFloat = 170, barH: CGFloat = 520, gap: CGFloat = 80
        let total = 3 * barW + 2 * gap
        var x = (1024 - total) / 2
        let y = (1024 - barH) / 2
        for _ in 0..<3 {
            let p = NSBezierPath(roundedRect: NSRect(x: x, y: y, width: barW, height: barH), xRadius: 85, yRadius: 85)
            mint.setFill()
            p.fill()
            x += barW + gap
        }
    }

    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
}

for size in [16, 32, 128, 256, 512] {
    try render(size, "icon_\(size)x\(size).png")
    try render(size * 2, "icon_\(size)x\(size)@2x.png")
}
let preview = directory.appendingPathComponent("\(cand).png")
try? FileManager.default.removeItem(at: preview)
try FileManager.default.copyItem(at: iconset.appendingPathComponent("icon_512x512.png"), to: preview)
print("rendered \(cand): \(iconset.path)")
