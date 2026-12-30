import AppKit
import Testing
@testable import Blame

@MainActor
struct PanelTests {
    /// Each letter is one point.
    nonisolated static let open = """
        .eeeeeeeeee........eeeeeeeeee.
        ehhhhhhhhhhe......ehhhhhhhhhhe
        ehhhhhhhhhhe......ehhhhhhhhhhe
        eYYYYKKYYYYe......eYYYYKKYYYYe
        eYYYYKKYYYYe......eYYYYKKYYYYe
        .eeYYKKYYee........eeYYKKYYee.
        ..eYYKKYYe..........eYYKKYYe..
        ...eeeeee............eeeeee...
        .............eeee.............
        ............eNNNNe............
        ............eNNNNe............
        .............eeee.............
        """
    nonisolated static let closed = """
        ..............................
        ..............................
        .eeeeeeeeee........eeeeeeeeee.
        eyyyyyyyyyye......eyyyyyyyyyye
        eyyyyyyyyyye......eyyyyyyyyyye
        .eeeeeeeeee........eeeeeeeeee.
        ..............................
        ..............................
        .............eeee.............
        ............eNNNNe............
        ............eNNNNe............
        .............eeee.............
        """

    @Test(arguments: [(false, open), (true, closed)])
    func eyes(isAsleep: Bool, drawing: String) {
        let rows = CatPicture.menuBar(isAsleep: isAsleep).map { String(String.UnicodeScalarView($0)) }
        #expect(rows.joined(separator: "\n") == drawing)
    }

    /// One picture for normal displays and one for Retina, each with sharp points in the right color.
    @Test(arguments: [false, true])
    func eyesOnEachDisplay(isAsleep: Bool) throws {
        let image = BlameApp.eyes(isAsleep: isAsleep)
        #expect(image.size == NSSize(width: 30, height: 12))
        #expect(!image.isTemplate)
        #expect(image.representations.map(\.pixelsWide) == [30, 60])
        let colors: [Unicode.Scalar: [Int]] = [
            ".": [0, 0, 0, 0], "e": [20, 20, 26, 255], "h": [50, 50, 62, 255], "Y": [252, 206, 62, 255], "y": [214, 160, 40, 255],
            "K": [12, 12, 16, 255], "N": [206, 128, 124, 255],
        ]
        let drawing = (isAsleep ? Self.closed : Self.open).split(separator: "\n").map { Array($0.unicodeScalars) }
        for (scale, picture) in zip([1, 2], image.representations) {
            let picture = try #require(picture as? NSBitmapImageRep)
            var pixel = [0, 0, 0, 0]
            for y in 0..<picture.pixelsHigh {
                for x in 0..<picture.pixelsWide {
                    picture.getPixel(&pixel, atX: x, y: y)
                    #expect(pixel == colors[drawing[y / scale][x / scale]])
                }
            }
        }
    }

    @Test(arguments: [
        (-3.0, "just now"), (59, "just now"), (60, "1 min ago"), (4 * 60 + 30, "4 min ago"), (59 * 60 + 59, "59 min ago"),
        (60 * 60, "1h ago"), (24 * 3600 - 1, "23h ago"), (24 * 3600, "1d ago"), (10 * 24 * 3600, "10d ago"),
    ] as [(Double, String)])
    func ago(seconds: Double, text: String) {
        #expect(Panel.ago(1_798_369_617, now: 1_798_369_617 + seconds) == text)
    }
}
