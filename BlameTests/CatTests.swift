import AppKit
import Testing
@testable import Blame

/// A finished picture from key-frames.txt, to compare with.
struct KeyFrame: CustomTestStringConvertible {
    let testDescription: String
    let pose: CatPose
    /// The whole picture, also the empty part around her.
    let rows: [String]

    /// A picture begins with a line like "== idle 45 at 18,27": which one, then column and row of its top left letter.
    static let all: [KeyFrame] = {
        let file = Bundle(for: Watched.self).url(forResource: "key-frames", withExtension: "txt")!
        let text = try! String(contentsOf: file, encoding: .utf8)
        return text.matches(of: /== (idle|sleep) (\d+) at (\d+),(\d+)\n((?:[.A-Za-z]+\n)+)/).map { match in
            let number = Int(match.2)!, column = Int(match.3)!, row = Int(match.4)!
            var rows = Array(repeating: String(repeating: ".", count: 76), count: 98)
            for (index, line) in match.5.split(separator: "\n").enumerated() {
                rows[row + index] = String(repeating: ".", count: column) + line + String(repeating: ".", count: 76 - column - line.count)
            }
            return KeyFrame(testDescription: "\(match.1) \(number)", pose: match.1 == "idle" ? .idle(number) : .sleep(number), rows: rows)
        }
    }()
}

struct CatPictureTests {
    @Test(arguments: KeyFrame.all)
    func letterByLetter(frame: KeyFrame) {
        #expect(CatPicture(frame.pose).rows.map { String(String.UnicodeScalarView($0)) } == frame.rows)
    }

    @Test func noKeyFrameIsMissing() {
        #expect(KeyFrame.all.map(\.testDescription) == ["idle 0", "idle 20", "idle 45", "idle 70", "idle 75", "sleep 0", "sleep 30"])
    }

    /// Every letter has a color, and what is empty can be seen through.
    @Test(arguments: [CatPose.idle(0), .idle(20), .sleep(0)])
    func colors(pose: CatPose) throws {
        let picture = CatPicture(pose)
        let image = picture.image
        #expect(image.width == 76 && image.height == 98)
        let bytes = [UInt8](try #require(image.dataProvider?.data) as Data)
        for (index, letter) in picture.rows.joined().enumerated() {
            #expect(bytes[4 * index + 3] == (letter == "." ? 0 : 255))
            if letter == "o" { #expect(bytes[4 * index..<4 * index + 3] == [92, 92, 108]) }
        }
    }
}

struct CatBehaviorTests {
    /// What she does from one moment to another. Nobody waits for it, the seconds are only counted.
    func play(from start: Double = 0, to end: Double, lastCommit: Double = 0, isStill: Bool = false) -> [(pose: CatPose, time: Double)] {
        var cat = CatBehavior(lastCommit: lastCommit, isStill: isStill)
        var shown: [(pose: CatPose, time: Double)] = []
        var now = start
        while now < end {
            let (pose, seconds) = cat.next(at: now)
            shown.append((pose, now))
            guard let seconds else { break }
            now += seconds
        }
        return shown
    }

    /// Ten hours in which she never falls asleep.
    @Test func shortEvents() {
        let shown = play(to: 36_000, lastCommit: 36_000)
        let still = shown.indices.filter { shown[$0].pose == .idle(0) }
        var blinks = 0, looks = 0, swings = 0
        for (start, end) in zip(still, still.dropFirst()) {
            let event = shown[(start + 1)..<end]
            #expect((6...14).contains(event.first!.time - shown[start].time))
            #expect(abs(shown[end].time - event.first!.time - Double(event.count) / 12) < 0.001)
            switch event.map(\.pose) {
            case CatPose.blink.map(CatPose.idle): blinks += 1
            case CatPose.look.map(CatPose.idle): looks += 1
            case CatPose.swing.map(CatPose.idle): swings += 1
            case let other: Issue.record("\(other) is not an event")
            }
        }
        #expect(looks > 0 && swings > 0)
        #expect(blinks > looks + swings)
    }

    @Test func fallsAsleep() {
        let shown = play(to: 1300)
        let asleep = shown.firstIndex { $0.pose == .sleep(0) }!
        #expect(shown[..<asleep].allSatisfy { if case .idle = $0.pose { true } else { false } })
        // An event that has begun may finish its picture.
        #expect((1200...1200.1).contains(shown[asleep].time))
        // One change every 2 seconds, and nothing else.
        for (index, picture) in shown[asleep...].enumerated() {
            #expect(picture.pose == .sleep(index.isMultiple(of: 2) ? 0 : 24))
            #expect(abs(picture.time - shown[asleep].time - 2 * Double(index)) < 0.001)
        }
    }

    @Test func aCommitWakesHer() {
        #expect(play(from: 5000, to: 5001).map(\.pose) == [.sleep(0)])
        let shown = play(from: 5000, to: 6300, lastCommit: 5000)
        #expect(shown.first?.pose == .idle(0))
        #expect((6200...6200.1).contains(shown.first { $0.pose == .sleep(0) }!.time))
    }

    @Test func reduceMotion() {
        let shown = play(to: 100_000, isStill: true)
        #expect(shown.map(\.pose) == [.idle(0), .sleep(0)])
        #expect(shown.map(\.time) == [0, 1200])
    }
}

@MainActor
struct CatWindowTests {
    func commit(written: Double) -> Commit {
        Commit(line: "0 1 A <a> 1798369617 +0200\tcommit: Add the snail race", written: written)!
    }

    @Test func onlyANewCommitWakesHer() {
        let cat = CatWindow()
        let start = cat.lastCommit
        cat.notice([commit(written: start - 3600)])
        #expect(cat.lastCommit == start)
        cat.notice([commit(written: start + 1), commit(written: start + 3)])
        #expect(cat.lastCommit == start + 3)
    }

    /// Drawn one below the other, her two windows give the whole picture, and no row is missing at the edge.
    @Test(arguments: [CatPose.idle(0), .idle(75), .sleep(0)])
    func twoWindows(pose: CatPose) throws {
        let cat = CatWindow()
        let picture = CatPicture(pose)
        #expect(cat.body.level.rawValue < CGWindowLevelForKey(.dockWindow) && cat.tail.level.rawValue > CGWindowLevelForKey(.dockWindow))
        var rows: [String] = []
        for panel in [cat.body, cat.tail] {
            let layer = try #require(panel.contentView?.layer)
            layer.contents = picture.image
            // Half the size, so that one letter is one point. Outside of a window macOS smooths what it makes larger.
            let height = Int(layer.bounds.height) / 2
            let context = try #require(CGContext(data: nil, width: 76, height: height, bitsPerComponent: 8, bytesPerRow: 4 * 76,
                                                 space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.scaleBy(x: 0.5, y: 0.5)
            layer.render(in: context)
            let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
            for row in 0..<height {
                rows.append((0..<76).map { bytes[4 * (76 * row + $0) + 3] == 0 ? "." : "#" }.joined())
            }
        }
        #expect(rows == picture.rows.map { $0.map { $0 == "." ? "." : "#" }.joined() })
    }

    /// Her middle is above the middle of the icon, and her two windows meet at the top edge of the Dock. Also on a display that is not the first.
    @Test(arguments: [16, 47.3, 48, 66.7, 67, 128])
    func wholePoints(tile: Double) {
        let layout = DockLayout(settings: ["tilesize": tile, "persistent-apps": DockLayoutTests.tiles(DockLayoutTests.apps)], running: [], screenWidth: 1920)
        let corner = CatWindow.corner(layout, on: CGRect(x: 1470, y: -124, width: 1920, height: 1080))
        #expect(corner.x == corner.x.rounded() && corner.y == corner.y.rounded())
        #expect(abs(corner.x + 2 * 31 - (1470 + 960 + layout.offset)) <= 0.5)
        #expect(abs(corner.y - (-124 + layout.height)) <= 0.5)
    }
}
