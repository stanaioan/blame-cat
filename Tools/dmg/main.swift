import AppKit

// Draws the background of the DMG's window: main <out.png> <1 or 2 pixels for each point>
// All numbers are points from the top left corner of the window's content, and one pixel of the cat is 4 x 4 points.

/// The window is 640 x 420 with its title bar, which leaves 388 on macOS 27. Older ones have a lower title bar,
/// so the picture goes on below that.
let size = CGSize(width: 640, height: 420)
/// Finder puts the icons with their middle at 204, and there they end at 256. The ground begins there.
let ground = 64
let resolution = Int(CommandLine.arguments[2])!
/// In the scene of the GIFs the ground is 17 rows lower.
let stage = Stage(x: 20, y: 17, columns: 160, rows: 105, scale: 4 * resolution, points: 4)

var picture = landscape(stage, ground: stage.y + ground)
// The app's only picture of her in which she looks to the right. There she looks at the bone, which is still in the rows above her.
stage.put(.reaction(.lazy, 4), into: &picture, column: stage.x + 80, row: stage.y + ground, without: 26)

func write(_ text: String, _ font: NSFont, middle: CGPoint, in context: CGContext) {
    let light = color(245, 245, 242)
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .init(kCTForegroundColorAttributeName as String): light]))
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    context.textPosition = CGPoint(x: (middle.x - width / 2).rounded(), y: (middle.y + font.capHeight / 2).rounded())
    CTLineDraw(line, context)
}

stage.draw(into: &picture) { context in
    context.translateBy(x: 4 * Double(stage.x), y: 4 * Double(stage.y))

    // The title looks like the terminal in the GIFs.
    context.addPath(CGPath(roundedRect: CGRect(x: 164, y: 24, width: 312, height: 40), cornerWidth: 10, cornerHeight: 10, transform: nil))
    context.setFillColor(color(24, 24, 30))
    context.fillPath()
    write("Drag her to Applications", NSFont(name: "Menlo-Bold", size: 18)!, middle: CGPoint(x: 320, y: 44), in: context)

    // Finder writes the names in black or in white. Both can be read equally well on this color, 4.6 : 1.
    context.setFillColor(color(130, 109, 154))
    for x in [140.0, 500] {
        context.fill(CGRect(x: x - 48, y: 276, width: 96, height: 24))
        context.fill(CGRect(x: x - 52, y: 280, width: 104, height: 16))
    }
    write("macOS blocks her the first time: System Settings > Privacy & Security > Open Anyway", .systemFont(ofSize: 11), middle: CGPoint(x: 320, y: 352), in: context)
}

let image = picture.withUnsafeMutableBytes {
    CGContext(data: $0.baseAddress, width: stage.width, height: stage.height, bitsPerComponent: 8, bytesPerRow: 4 * stage.width,
              space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
}
let file = NSBitmapImageRep(cgImage: image)
file.size = size
try file.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
