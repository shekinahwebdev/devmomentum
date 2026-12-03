import AppKit
import CoreGraphics

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let widePath = CommandLine.arguments[2]
let squarePath = CommandLine.arguments[3]
let branding = root.appendingPathComponent("Resources/Branding", isDirectory: true)
let iconset = root.appendingPathComponent("Resources/AppIcon.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: branding, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

struct RGBA {
    var r, g, b, a: UInt8
}

func loadPixels(_ path: String) -> (width: Int, height: Int, pixels: [RGBA]) {
    let image = NSImage(contentsOfFile: path)!
    var proposed = CGRect(origin: .zero, size: image.size)
    let cg = image.cgImage(forProposedRect: &proposed, context: nil, hints: nil)!
    let width = cg.width
    let height = cg.height
    var pixels = [RGBA](repeating: RGBA(r: 0, g: 0, b: 0, a: 255), count: width * height)
    pixels.withUnsafeMutableBytes { raw in
        let context = CGContext(
            data: raw.baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    return (width, height, pixels)
}

func writePNG(_ pixels: [RGBA], width: Int, height: Int, to url: URL) {
    var copy = pixels
    let image: CGImage = copy.withUnsafeMutableBytes { raw in
        let context = CGContext(
            data: raw.baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return context.makeImage()!
    }
    let rep = NSBitmapImageRep(cgImage: image)
    let data = rep.representation(using: .png, properties: [:])!
    try! data.write(to: url)
}

func crop(_ pixels: [RGBA], width: Int, height: Int) -> (pixels: [RGBA], width: Int, height: Int) {
    var minX = width, minY = height, maxX = 0, maxY = 0
    for y in 0..<height {
        for x in 0..<width where pixels[y * width + x].a > 8 {
            minX = min(minX, x)
            minY = min(minY, y)
            maxX = max(maxX, x)
            maxY = max(maxY, y)
        }
    }
    let cropWidth = maxX - minX + 1
    let cropHeight = maxY - minY + 1
    var output = [RGBA](repeating: RGBA(r: 0, g: 0, b: 0, a: 0), count: cropWidth * cropHeight)
    for y in 0..<cropHeight {
        for x in 0..<cropWidth {
            output[y * cropWidth + x] = pixels[(y + minY) * width + (x + minX)]
        }
    }
    return (output, cropWidth, cropHeight)
}

func clearEdge(_ pixels: inout [RGBA], width: Int, height: Int, matches: (RGBA) -> Bool) {
    var seen = [Bool](repeating: false, count: width * height)
    var queue: [Int] = []
    func push(_ index: Int) {
        guard !seen[index], matches(pixels[index]) else { return }
        seen[index] = true
        queue.append(index)
    }
    for x in 0..<width {
        push(x)
        push((height - 1) * width + x)
    }
    for y in 0..<height {
        push(y * width)
        push(y * width + width - 1)
    }
    var cursor = 0
    while cursor < queue.count {
        let index = queue[cursor]
        cursor += 1
        pixels[index] = RGBA(r: 0, g: 0, b: 0, a: 0)
        let x = index % width
        let y = index / width
        if x > 0 { push(index - 1) }
        if x + 1 < width { push(index + 1) }
        if y > 0 { push(index - width) }
        if y + 1 < height { push(index + width) }
    }
}

var wide = loadPixels(widePath)
clearEdge(&wide.pixels, width: wide.width, height: wide.height) { pixel in
    let maxChannel = max(pixel.r, pixel.g, pixel.b)
    let minChannel = min(pixel.r, pixel.g, pixel.b)
    return Int(maxChannel) - Int(minChannel) < 18 && maxChannel > 210
}
let logo = crop(wide.pixels, width: wide.width, height: wide.height)
writePNG(logo.pixels, width: logo.width, height: logo.height, to: branding.appendingPathComponent("DevMomentumLogo.png"))

var square = loadPixels(squarePath)
clearEdge(&square.pixels, width: square.width, height: square.height) { pixel in
    pixel.r < 8 && pixel.g < 8 && pixel.b < 8
}
writePNG(square.pixels, width: square.width, height: square.height, to: branding.appendingPathComponent("DevMomentumSymbol.png"))
writePNG(square.pixels, width: square.width, height: square.height, to: root.appendingPathComponent("Resources/AppIcon-1024.png"))

writePNG(menuBarTemplate(from: square.pixels, width: square.width, height: square.height), width: 36, height: 36, to: branding.appendingPathComponent("MenuBarTemplate.png"))
writeWordmark(to: branding.appendingPathComponent("DevMomentumWordmark.png"))

func menuBarTemplate(from pixels: [RGBA], width: Int, height: Int) -> [RGBA] {
    _ = pixels
    _ = width
    _ = height
    // The icon glow joins neighbouring blocks, so the menu-bar mark uses the same
    // four ascending columns as solid squares instead of a blurred trace.
    let side = 36
    var template = [RGBA](repeating: RGBA(r: 0, g: 0, b: 0, a: 0), count: side * side)
    for block in geometricBlocks(in: side) {
        for y in block.minY...block.maxY where y >= 0 && y < side {
            for x in block.minX...block.maxX where x >= 0 && x < side {
                template[y * side + x] = RGBA(r: 0, g: 0, b: 0, a: 255)
            }
        }
    }
    return template
}

func geometricBlocks(in side: Int) -> [(minX: Int, minY: Int, maxX: Int, maxY: Int)] {
    let columns = 4
    let padding = 3
    let gap = 2
    let cell = (side - padding * 2 - gap * (columns - 1)) / columns
    var blocks: [(minX: Int, minY: Int, maxX: Int, maxY: Int)] = []
    for column in 0..<columns {
        for row in 0..<(column + 1) {
            let minX = padding + column * (cell + gap)
            let maxY = side - padding - 1 - row * (cell + gap)
            blocks.append((minX, maxY - cell + 1, minX + cell - 1, maxY))
        }
    }
    return blocks
}

func writeWordmark(to url: URL) {
    let text = "DevMomentum" as NSString
    let font = NSFont.systemFont(ofSize: 72, weight: .semibold)
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor(srgbRed: 12 / 255, green: 14 / 255, blue: 16 / 255, alpha: 1)
    ]
    let measured = text.size(withAttributes: attributes)
    let width = Int(ceil(measured.width)) + 8
    let height = Int(ceil(measured.height)) + 8
    var pixels = [RGBA](repeating: RGBA(r: 0, g: 0, b: 0, a: 0), count: width * height)
    let image: CGImage = pixels.withUnsafeMutableBytes { raw in
        let context = CGContext(
            data: raw.baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let ns = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ns
        text.draw(at: NSPoint(x: 4, y: 4), withAttributes: attributes)
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()!
    }
    _ = image
    writePNG(pixels, width: width, height: height, to: url)
}

let master = root.appendingPathComponent("Resources/AppIcon-1024.png").path
let sizes = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]
for (size, name) in sizes {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
    process.arguments = ["-z", "\(size)", "\(size)", master, "--out", iconset.appendingPathComponent(name).path]
    try process.run()
    process.waitUntilExit()
    if process.terminationStatus != 0 { fputs("sips failed for \(name)\n", stderr); exit(1) }
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
if iconutil.terminationStatus != 0 { fputs("iconutil failed\n", stderr); exit(1) }
print("Prepared branding assets")
