import CoreGraphics
import Foundation

/// A movement of the cat, and the number of a picture in it. There are 12 pictures a second.
nonisolated enum CatPose: Hashable {
    case idle(Int), sleep(Int)

    /// The short events in idle. In all other pictures of it she sits still.
    static let blink = 20..<23, look = 40..<58, swing = 66..<84
}

/// Blame, the black cat. One letter is one pixel, and "." is empty.
nonisolated struct CatPicture {
    static let width = 76, height = 98
    /// The top edge of the Dock is where this row begins.
    static let dockRow = 52
    /// The cat is 18 wide, and her middle is where this column begins.
    static let middleColumn = 31

    private(set) var rows = [[Unicode.Scalar]](repeating: .init(repeating: ".", count: width), count: height)

    init(_ pose: CatPose) {
        switch pose {
        case .idle(let number): idle(number)
        case .sleep(let number): sleep(number)
        }
        outline()
    }

    // MARK: Movements

    /// She sits. 96 pictures.
    private mutating func idle(_ number: Int) {
        let look = (40..<52).contains(number) ? -1 : 0
        let isBlinking = CatPose.blink.contains(number) || (56..<58).contains(number)

        tail(swing: CatPose.swing.contains(number) ? Double(number - 66) / 18 : 0)
        draw(Self.body, x: 22, y: 41)
        draw(Self.whiskers, x: 19 + look, y: 38)
        draw(Self.head, x: 22 + look, y: 28)
        if isBlinking {
            draw(Self.closedEyes, x: 24 + look, y: 36)
        } else {
            draw(Self.openEyes, x: 24 + look, y: 34)
            draw(Self.pupils, x: 26 + 2 * look, y: 34)
        }
    }

    /// Curled up and asleep. 48 pictures, and in the second half her back is one pixel higher.
    private mutating func sleep(_ number: Int) {
        let breath = number % 48 >= 24 ? 1 : 0

        draw(Self.curledBody, x: 20, y: 42 - breath)
        if breath == 1 { draw("BBBBBBBBBBBBBBBBBBBB", x: 22, y: 51) }
        draw(Self.head, x: 17, y: 39)
        draw(Self.closedEyes, x: 19, y: 47)
        draw(Self.curledTail, x: 21, y: 49)
    }

    /// The tail hangs down in front of the Dock. It swings once from 0 to 1, and the tip follows a little later.
    private mutating func tail(swing: Double) {
        for row in 0..<15 {
            let part = Double(row) / 15
            let bend = 3.2 * sin(part * .pi * 0.9) + 2.4 * part * sin(swing * 2 * .pi - part * 2.2)
            draw(part > 0.35 && part < 0.8 ? "BBB" : "BB", x: Int((36 + bend).rounded()), y: 49 + row)
        }
    }

    // MARK: Drawing

    private mutating func draw(_ part: String, x: Int, y: Int) {
        for (row, line) in part.split(separator: "\n").enumerated() {
            for (column, letter) in line.unicodeScalars.enumerated() where letter != "." {
                rows[y + row][x + column] = letter
            }
        }
    }

    /// One pixel around her black fur, so that she can be seen on a dark wallpaper.
    private mutating func outline() {
        let cat = rows
        for y in 1..<Self.height - 1 {
            for x in 1..<Self.width - 1 where cat[y][x] == "." {
                if cat[y - 1][x] == "B" || cat[y + 1][x] == "B" || cat[y][x - 1] == "B" || cat[y][x + 1] == "B" {
                    rows[y][x] = "o"
                }
            }
        }
    }

    /// One pixel for each letter.
    var image: CGImage {
        let bytes = rows.joined().flatMap { Self.colors[$0] ?? [0, 0, 0, 0] }
        return CGImage(width: Self.width, height: Self.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 4 * Self.width,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: CGDataProvider(data: Data(bytes) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }

    // MARK: Parts

    private static let colors: [Unicode.Scalar: [UInt8]] = [
        "B": [19, 19, 24, 255], "h": [50, 50, 62, 255], "p": [98, 68, 78, 255], "N": [206, 128, 124, 255],
        "Y": [252, 206, 62, 255], "y": [214, 160, 40, 255], "K": [12, 12, 16, 255], "o": [92, 92, 108, 255],
    ]

    private static let head = """
        .B..............B.
        .BB............BB.
        .BBB..........BBB.
        .BpBB........BBpB.
        .BppBBBBBBBBBBppB.
        .BBBBBBBBBBBBBBBB.
        BBBBBBBBBBBBBBBBBB
        BBBBBBBBBBBBBBBBBB
        BBBBBBBBBBBBBBBBBB
        BBBBBBBBBBBBBBBBBB
        BBBBBBBBNNBBBBBBBB
        .BBBBBBhBBhBBBBBB.
        ..BBBBBBhhBBBBBB..
        ...BBBBBBBBBBBB...
        """
    private static let openEyes = """
        .YYY......YYY.
        YYYYY....YYYYY
        YYYYY....YYYYY
        .YYY......YYY.
        """
    private static let pupils = """
        K........K
        K........K
        K........K
        K........K
        """
    private static let closedEyes = "yyyyy....yyyyy"
    private static let whiskers = """
        hhh..................hhh
        ........................
        .hh..................hh.
        h......................h
        """
    private static let body = """
        ....BBBBBBBBBB....
        ...BBBBBBBBBBBB...
        ...BBBBBBBBBBBB...
        ..BBBBBBBBBBBBBB..
        ..BBBBBBBBBBBBBB..
        .BBBBhBBBBBBhBBBB.
        .BBBhBBBhhBBBhBBB.
        .BBBhBBBhhBBBhBBB.
        .BBBhBBBhhBBBhBBB.
        ..BBBBBBhhBBBBBB..
        ...BBhBBBBBBhBB...
        """
    private static let curledBody = """
        ........BBBBBBBBBB......
        .....BBBBBBBBBBBBBBBB...
        ...BBBBBBBBBBBBBBBBBBB..
        ..BBBBBBBBBBBBBBBBBBBBB.
        .BBBBBBBBBBBBBBBBBBBBBB.
        .BBBBBBBBBBBBBBBhBBBBBBB
        BBBBBBBBBBBBBBBBBhBBBBBB
        BBBBBBBBBBBBBBBBBhBBBBBB
        .BBBBBBBBBBBBBBBBBBBBBBB
        ..BBBBBBBBBBBBBBBBBBBBB.
        """
    private static let curledTail = """
        ............hhhhhhhhh
        ...BBBBBBBBBBBBBBBBB.
        BBBBBBBBBBBBBBBBBBBB.
        """
}
