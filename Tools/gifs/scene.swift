import AppKit

// The invented scene around the cat, for the GIFs and for the window of the DMG.

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ red: Int, _ green: Int, _ blue: Int, _ alpha: Double = 1) -> CGColor {
    CGColor(colorSpace: sRGB, components: [Double(red) / 255, Double(green) / 255, Double(blue) / 255, alpha])!
}

/// The whole scene is 200 x 112 pixels of the cat. A loop shows a part of it, and each of these pixels is `scale` pixels wide.
struct Stage {
    var x = 0, y = 0, columns = 200, rows = 112, scale = 5, corner = 28.0
    /// How many points of a drawing one of these pixels is.
    var points = 5.0
    var width: Int { columns * scale }
    var height: Int { rows * scale }

    /// Around her: from the highest fish to the ground below the Dock.
    static let part = Stage(x: 100, y: 29, columns: 100, rows: 81, scale: 4, corner: 20)

    /// Draws into a picture. The drawing counts in points from the top left of the whole scene, which is 1000 x 560 of them.
    func draw(into picture: inout [UInt8], _ drawing: (CGContext) -> Void) {
        picture.withUnsafeMutableBytes {
            let context = CGContext(data: $0.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 4 * width,
                                    space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.translateBy(x: 0, y: Double(height))
            context.scaleBy(x: Double(scale) / points, y: -Double(scale) / points)
            context.translateBy(x: -points * Double(x), y: -points * Double(y))
            drawing(context)
        }
    }

    /// Fills one pixel of the cat's size.
    func fill(_ picture: inout [UInt8], column: Int, row: Int, _ color: some Collection<UInt8>) {
        guard (x..<x + columns).contains(column), (y..<y + rows).contains(row) else { return }
        for line in 0..<scale {
            var index = 4 * (((row - y) * scale + line) * width + (column - x) * scale)
            for _ in 0..<scale {
                picture.replaceSubrange(index..<index + 4, with: color)
                index += 4
            }
        }
    }

    /// Puts the cat with her middle in this column and sitting on this row. One pixel for each letter, straight out of the app.
    func put(_ pose: CatPose, into picture: inout [UInt8], column: Int, row: Int, without top: Int = 0) {
        let cat = CatPicture(pose).image, bytes = cat.dataProvider!.data! as Data
        for y in top..<cat.height {
            for x in 0..<cat.width {
                let index = 4 * (y * cat.width + x)
                guard bytes[index + 3] == 255 else { continue }
                fill(&picture, column: column - CatPicture.middleColumn + x, row: row - CatPicture.dockRow + y, bytes[index..<index + 4])
            }
        }
    }
}

/// The sky at dusk with two rows of hills. From the row `ground` on, everything is flat ground.
func landscape(_ stage: Stage, ground: Int = .max) -> [UInt8] {
    let sky: [[Double]] = [[112, 106, 158], [140, 122, 170], [172, 140, 176], [202, 158, 174], [224, 178, 168], [238, 198, 164]]
    let pattern: [[Double]] = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    func hill(_ x: Double, _ top: Double, _ height: Double, _ width: Double, _ start: Double) -> Double {
        top + height * sin(x / width + start) + height * 0.5 * sin(x / width * 2.3 + start * 2)
    }

    var picture = [UInt8](repeating: 0, count: 4 * stage.width * stage.height)
    for row in stage.y..<stage.y + stage.rows {
        for column in stage.x..<stage.x + stage.columns {
            let x = Double(column), y = Double(row)
            let level = min(y / (112 * 0.86), 1) * 4.999 + pattern[row % 4][column % 4] / 16 * 0.999
            let color: [Double] = if row >= ground || y > hill(x, 81, 5, 15, 4) {
                [92, 80, 124]
            } else if y > hill(x, 70, 7, 23, 1) {
                [126, 104, 150]
            } else {
                sky[min(Int(level), 5)]
            }
            stage.fill(&picture, column: column, row: row, color.map(UInt8.init) + [255])
        }
    }
    return picture
}
