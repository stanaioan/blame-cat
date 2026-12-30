import CoreGraphics
import Foundation

/// A movement of the cat, and the number of a picture in it. There are 12 pictures a second.
nonisolated enum CatPose: Hashable {
    case idle(Int), sleep(Int), reaction(Verdict, Int)

    /// The short events in idle. In all other pictures of it she sits still.
    static let blink = 20..<23, look = 40..<58, swing = 66..<84

    /// How many pictures her reaction to a commit has, and which one is shown alone with Reduce Motion.
    static func reaction(to verdict: Verdict) -> (count: Int, still: Int) {
        switch verdict {
        case .fat: (64, 30)
        case .small: (44, 14)
        case .lazy: (88, 50)
        }
    }
}

/// Blame, the black cat. One letter is one pixel, and "." is empty.
nonisolated struct CatPicture {
    /// A falling bone needs all of it: with its outline it reaches the last column while it turns, and passes the highest Dock,
    /// which has 155 points, or 78 rows below its top edge.
    static let width = 81, height = 130
    /// The top edge of the Dock is where this row begins.
    static let dockRow = 52
    /// The cat is 18 wide, and her middle is where this column begins.
    static let middleColumn = 31

    private(set) var rows = [[Unicode.Scalar]](repeating: .init(repeating: ".", count: width), count: height)

    init(_ pose: CatPose) {
        switch pose {
        case .idle(let number): idle(number)
        case .sleep(let number): sleep(number)
        case .reaction(.fat, let number): fat(number)
        case .reaction(.small, let number): small(number)
        case .reaction(.lazy, let number): lazy(number)
        }
        outline()
    }

    // MARK: Movements

    /// She sits. 96 pictures.
    private mutating func idle(_ number: Int) {
        let isBlinking = CatPose.blink.contains(number) || (56..<58).contains(number)
        sit(isBlinking ? .closed : .open, look: (40..<52).contains(number) ? -1 : 0,
            swing: CatPose.swing.contains(number) ? Double(number - 66) / 18 : 0)
    }

    /// Curled up and asleep. 48 pictures, and in the second half her back is one pixel higher.
    private mutating func sleep(_ number: Int) {
        let breath = number % 48 >= 24 ? 1 : 0

        draw(Self.curledBody, x: 20, y: 42 - breath)
        if breath == 1 { draw("BBBBBBBBBBBBBBBBBBBB", x: 22, y: 51) }
        draw(Self.head, x: 17, y: 39)
        draw(Eyes.closed.rawValue, x: 19, y: 45)
        draw(Self.curledTail, x: 21, y: 49)
    }

    /// A good message: she jumps for a fat fish. 64 pictures.
    private mutating func fat(_ number: Int) {
        let jump = (14..<22).contains(number) ? [4, 10, 14, 16, 16, 14, 9, 3][number - 14] : 0
        switch number {
        case ..<4: sit(.open)
        case ..<9: sit(.wide, nod: -1)
        case ..<14: crouch(.wide, wiggle: number % 2, swing: Double(number) / 5)
        case ..<22: leap(number < 17 ? .wide : .happy, height: jump)
        case ..<24: crouch(.happy)
        case ..<56: sit(.happy, nod: number < 48 ? number / 2 % 2 : 0)
        default: sit(.open)
        }
        switch number {
        case 4..<7: draw(Self.fatFish, x: 22, y: 1, dots: number - 3)
        case 7..<17: draw(Self.fatFish, x: 22, y: 1)
        case 17..<22: draw(Self.fatFish, x: 22, y: 21 - jump)
        case 22..<24: draw(Self.fatFish, x: 22, y: 43)
        case 24..<46: eat(Self.fatFish, x: 22, y: 41, left: 18 - (number - 24) / 4 * 3, crumbs: 3, number)
        case 47..<57: draw(number < 54 ? Self.heart : Self.fadingHeart, x: 44, y: 25 - (number - 47) / 2)
        default: break
        }
    }

    /// An ordinary message: a small fish, eaten sitting down. 44 pictures.
    private mutating func small(_ number: Int) {
        switch number {
        case ..<3: sit(.open)
        case ..<10: sit(.wide, nod: number < 9 ? -1 : 0)
        case ..<36: sit(.happy, nod: (12..<30).contains(number) ? number / 2 % 2 : 0)
        default: sit(.open)
        }
        switch number {
        case 2..<5: draw(Self.smallFish, x: 25, y: 6, dots: number - 1)
        case 5..<11: draw(Self.smallFish, x: 25, y: 6 + Int(36 * pow(Double(number - 4) / 6, 1.7)))
        case 11..<29: eat(Self.smallFish, x: 25, y: 42, left: 13 - (number - 11) / 5 * 4, crumbs: 2, number)
        default: break
        }
    }

    /// A lazy message: a bone, pushed off the Dock while she looks at you. 88 pictures.
    private mutating func lazy(_ number: Int) {
        switch number {
        case ..<3: sit(.open)
        case ..<28: sit(.open, look: 1, nod: number < 14 ? 0 : 1)
        case ..<36: sit(.half)
        case ..<57: sit(.half, reach: number < 39 ? 0 : min(4, 1 + (number - 39) / 4))
        case ..<62: sit(.half, reach: number < 59 ? 9 : 5)
        case ..<76: sit(.half)
        case ..<79: sit(.closed)
        default: sit(.open)
        }
        switch number {
        case ..<2: break
        case ..<5: draw(Self.bone, x: 42, y: 6, dots: number - 1)
        case ..<11: draw(Self.bone, x: 42, y: Int((6 + 41 * pow(Double(number - 4) / 6, 1.7)).rounded()))
        case ..<17: draw(Self.bone, x: 42, y: 47 - [0, 3, 4, 3, 0, 1][number - 11])
        case ..<39: draw(Self.bone, x: 42, y: 47)
        case ..<57: draw(Self.bone, x: 42 + min(4, 1 + (number - 39) / 4), y: 47)
        case ..<61: draw(Self.bone, x: 46 + [4, 7, 9, 10][number - 57], y: 47)
        case ..<65: turnBone(x: 56, y: 47 + number % 2, degrees: 8 * (number - 60))
        default:
            // It tips over the edge and falls faster and faster.
            let fall = number - 64
            turnBone(x: 56 + fall / 2, y: 47 + Int(0.9 * Double(fall * fall)), degrees: 32 + 20 * fall)
        }
    }

    // MARK: Postures

    /// She sits. Her head turns to a side with `look` and goes up or down with `nod`, and `reach` stretches her arm out.
    private mutating func sit(_ eyes: Eyes, look: Int = 0, nod: Int = 0, swing: Double = 0, reach: Int? = nil) {
        tail(x: 36, width: 2.4, swing: swing)
        draw(Self.body, x: 22, y: 41)
        if let reach {
            let arm = String(repeating: "B", count: 5 + reach)
            for y in 44..<47 { draw(arm, x: 33, y: y) }
            draw(Self.paw, x: 36 + reach, y: 43)
            draw("hhhh", x: 33, y: 43)
        }
        head(eyes, look: look, y: 28 + nod)
    }

    private mutating func crouch(_ eyes: Eyes, wiggle: Int = 0, swing: Double = 0) {
        tail(x: 37, width: 3.4, swing: swing)
        draw(Self.crouchedBody, x: 22 + wiggle, y: 46)
        head(eyes, y: 35)
    }

    /// She jumps, this high above the Dock.
    private mutating func leap(_ eyes: Eyes, height: Int) {
        draw(Self.stretchedBody, x: 21, y: 24 - height)
        head(eyes, y: 27 - height)
    }

    private mutating func head(_ eyes: Eyes, look: Int = 0, y: Int) {
        draw(Self.whiskers, x: 19 + look, y: y + 10)
        draw(Self.head, x: 22 + look, y: y)
        draw(eyes.rawValue, x: 24 + look, y: y + 6)
        if eyes == .open { draw(Self.pupils, x: 26 + 2 * look, y: y + 6) }
    }

    /// The tail hangs down in front of the Dock. It swings once from 0 to 1, and the tip follows a little later.
    private mutating func tail(x: Double, width: Double, swing: Double) {
        for row in 0..<15 {
            let part = Double(row) / 15
            let bend = 3.2 * sin(part * .pi * 0.9) + width * part * sin(swing * 2 * .pi - part * 2.2)
            draw(part > 0.35 && part < 0.8 ? "BBB" : "BB", x: Int((x + bend).rounded()), y: 49 + row)
        }
    }

    /// Only the first columns of the fish are left, and crumbs fly.
    private mutating func eat(_ fish: String, x: Int, y: Int, left: Int, crumbs: Int, _ number: Int) {
        draw(fish, x: x, y: y, columns: left)
        for crumb in 0..<crumbs where (number + 2 * crumb) % 6 < 4 {
            draw("F", x: x + left + 2 * crumb - 1, y: y + 3 + (number + crumb) % 4)
        }
    }

    /// The bone turns around its middle.
    private mutating func turnBone(x: Int, y: Int, degrees: Int) {
        let bone = Self.letters(Self.bone)
        let angle = Double(degrees) * .pi / 180, sine = sin(angle), cosine = cos(angle)
        for row in -11..<11 where y + 3 + row < Self.height {
            for column in -11..<11 {
                // Which pixel of the bone comes here.
                let right = Double(column) + 0.5, down = Double(row) + 0.5
                let boneRow = 3 + Int((down * cosine - right * sine).rounded(.down))
                let boneColumn = 10 + Int((right * cosine + down * sine).rounded(.down))
                guard bone.indices.contains(boneRow), bone[boneRow].indices.contains(boneColumn) else { continue }
                let letter = bone[boneRow][boneColumn]
                if letter != "." { rows[y + 3 + row][x + 10 + column] = letter }
            }
        }
    }

    // MARK: Drawing

    /// Draws a part, or only its first columns. With 1 to 3 dots of 4 it is just appearing.
    private mutating func draw(_ part: String, x: Int, y: Int, columns: Int = width, dots: Int = 4) {
        for (row, line) in part.split(separator: "\n").enumerated() {
            for (column, letter) in line.unicodeScalars.prefix(columns).enumerated() where letter != "." {
                let x = x + column, y = y + row
                if (7 * x + 5 * y + x * y) % 4 < dots { rows[y][x] = letter }
            }
        }
    }

    /// One pixel around her black fur and around the bone, so that she can be seen on a dark wallpaper and the bone on a light one.
    private mutating func outline() {
        for (y, row) in rows.enumerated() {
            for (x, letter) in row.enumerated() where letter == "B" || letter == "W" {
                for (x, y) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
                where rows.indices.contains(y) && row.indices.contains(x) && rows[y][x] == "." {
                    rows[y][x] = "o"
                }
            }
        }
    }

    var image: CGImage { Self.image(rows) }

    /// One pixel for each letter.
    static func image(_ rows: [[Unicode.Scalar]]) -> CGImage {
        let bytes = rows.joined().flatMap { colors[$0] ?? [0, 0, 0, 0] }
        return CGImage(width: rows[0].count, height: rows.count, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 4 * rows[0].count,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: CGDataProvider(data: Data(bytes) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }

    // MARK: Menu bar and panel

    /// Her eyes and her nose alone.
    static func face(isAsleep: Bool) -> [[Unicode.Scalar]] {
        letters(isAsleep ? sleepingFace : face)
    }

    /// What she gets for a commit.
    static func gift(for verdict: Verdict) -> [[Unicode.Scalar]] {
        switch verdict {
        case .fat: letters(fatFish)
        case .small: letters(smallFish)
        case .lazy: letters(bone)
        }
    }

    /// Her face for the menu bar, one pixel for each point: a letter is 2 x 2 points, and around everything there is an edge of one point,
    /// so that she can be seen on a light menu bar too.
    static func menuBar(isAsleep: Bool) -> [[Unicode.Scalar]] {
        let face = enlarged(face(isAsleep: isAsleep), by: 2)
        func letter(_ x: Int, _ y: Int) -> Unicode.Scalar {
            face.indices.contains(y) && face[y].indices.contains(x) ? face[y][x] : "."
        }
        return (-1...face.count).map { y in
            (-1...face[0].count).map { x in
                if letter(x, y) != "." { return letter(x, y) }
                return [letter(x - 1, y), letter(x + 1, y), letter(x, y - 1), letter(x, y + 1)].allSatisfy { $0 == "." } ? "." : "e"
            }
        }
    }

    static func enlarged(_ rows: [[Unicode.Scalar]], by scale: Int) -> [[Unicode.Scalar]] {
        rows.flatMap { row in repeatElement(row.flatMap { repeatElement($0, count: scale) }, count: scale) }
    }

    private static func letters(_ part: String) -> [[Unicode.Scalar]] {
        part.split(separator: "\n").map { Array($0.unicodeScalars) }
    }

    // MARK: Parts

    private static let colors: [Unicode.Scalar: [UInt8]] = [
        "B": [19, 19, 24, 255], "h": [50, 50, 62, 255], "p": [98, 68, 78, 255], "N": [206, 128, 124, 255],
        "Y": [252, 206, 62, 255], "y": [214, 160, 40, 255], "K": [12, 12, 16, 255], "o": [92, 92, 108, 255],
        "W": [238, 238, 232, 255], "F": [150, 176, 196, 255], "f": [108, 134, 158, 255], "R": [214, 84, 74, 255],
        "e": [20, 20, 26, 255],
    ]

    private enum Eyes: String {
        /// The pupils are not in here, because they move.
        case open = """
            .YYY......YYY.
            YYYYY....YYYYY
            YYYYY....YYYYY
            .YYY......YYY.
            """
        case wide = """
            .KKK......KKK.
            YWKKY....YWKKY
            YKKKY....YKKKY
            .KKK......KKK.
            """
        case half = """
            ..............
            hhhhh....hhhhh
            YYKYY....YYKYY
            .YKY......YKY.
            """
        case happy = """
            ..............
            .YYY......YYY.
            Y...Y....Y...Y
            """
        case closed = """
            ..............
            ..............
            yyyyy....yyyyy
            """
    }

    private static let face = """
        hhhhh....hhhhh
        YYKYY....YYKYY
        .YKY......YKY.
        ..............
        ......NN......
        """
    private static let sleepingFace = """
        ..............
        yyyyy....yyyyy
        ..............
        ..............
        ......NN......
        """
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
    private static let pupils = """
        K........K
        K........K
        K........K
        K........K
        """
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
    private static let paw = """
        BBB
        BBh
        BBB
        BBh
        """
    private static let crouchedBody = """
        ..BBBBBBBBBBBBBB..
        .BBBBBBBBBBBBBBBB.
        BBBhBBBBBBBBBBhBBB
        BBBhBBBBhhBBBBhBBB
        BBBBBBBBhhBBBBBBBB
        .BBBhBBBBBBBBhBBB.
        """
    private static let stretchedBody = """
        BpB..............BpB
        BBB..............BBB
        BBB..............BBB
        BBB..............BBB
        BBB..............BBB
        BBB..............BBB
        BBB..............BBB
        BBB..............BBB
        BBB..............BBB
        BBB..............BBB
        BBB..............BBB
        BBB..............BBB
        BBBBBBBBBBBBBBBBBBBB
        BBBBBBBBBBBBBBBBBBBB
        BBBBBBBBBBBBBBBBBBBB
        ..BBBBBBBBBBBBBBBB..
        ..BBBBBBBBBBBBBBBB..
        ......BBBBBBBB......
        .....BBBBBBBBBB.....
        .....BBBBBBBBBB.....
        .....BBBBBBBBBB.....
        .....BBBBBBBBBB.....
        ....BBBBBBBBBBBB....
        ....BBBBBhhBBBBB....
        ....BBBBBB..BBBB....
        ....BBB.BB...BBB....
        ....BBB.BB...BBB....
        ...BBB..BB....BBB...
        ........BB..........
        ........BBB.........
        ........BBB.........
        .........BB.........
        .........BB.........
        .........BB.........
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
    private static let fatFish = """
        .....FFFFFFF.....F
        ..FFFFFFFFFFFF..FF
        .FFFFfFFFfFFFFFFFF
        FFKFFFfFFFfFFFFFFF
        FFFFFfFFFfFFFFFFFF
        .FFFFFFFFFFFFFFFFF
        ..FFFFFFFFFFFF..FF
        .....fffffff.....F
        """
    private static let smallFish = """
        ....FFFF....F
        ..FFFFFFFF.FF
        .FKFFfFfFFFFF
        .FFFfFfFFFFFF
        ..FFFFFFFF.FF
        ....ffff....F
        """
    private static let bone = """
        .WWW...W..W..W..W
        WWKWW..W..W..W.WW
        WWWWWWWWWWWWWWWW.
        .WWWW..W..W..W.WW
        .......W..W..W..W
        """
    private static let heart = """
        .RR.RR.
        RRRRRRR
        RRRRRRR
        .RRRRR.
        ..RRR..
        ...R...
        """
    private static let fadingHeart = """
        ..R.R..
        .R.R.R.
        R.R.R.R
        .R.R.R.
        ..R.R..
        ...R...
        """
}
