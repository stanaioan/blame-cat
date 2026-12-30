import AppKit
import CryptoKit
import Testing
@testable import Blame

/// Pictures made by anim.py, to compare with.
enum Drawings {
    static func text(_ file: String) -> String {
        try! String(contentsOf: Bundle(for: Watched.self).url(forResource: file, withExtension: "txt")!, encoding: .utf8)
    }

    static func pose(_ name: Substring, _ number: Int) -> CatPose {
        switch name {
        case "idle": .idle(number)
        case "sleep": .sleep(number)
        case "fat": .reaction(.fat, number)
        case "small": .reaction(.small, number)
        default: .reaction(.lazy, number)
        }
    }

    /// From the lines in reactions.txt, like "fat 0 2d77e0492bbfd71b": which picture, and its checksum.
    static let checksums = text("reactions").matches(of: /(fat|small|lazy) (\d+) ([0-9a-f]{16})\n/).map { match in
        (name: "\(match.1) \(match.2)", pose: pose(match.1, Int(match.2)!), checksum: String(match.3))
    }
}

/// A finished picture from key-frames.txt, letter by letter.
struct KeyFrame: CustomTestStringConvertible {
    let testDescription: String
    let pose: CatPose
    /// The whole picture, also the empty part around her.
    let rows: [String]

    /// A picture begins with a line like "== idle 45 at 18,27": which one, then column and row of its top left letter.
    static let all: [KeyFrame] = {
        Drawings.text("key-frames").matches(of: /== (idle|sleep|small|fat|lazy) (\d+) at (\d+),(\d+)\n((?:[.A-Za-z]+\n)+)/).map { match in
            let column = Int(match.3)!, row = Int(match.4)!
            var rows = Array(repeating: String(repeating: ".", count: 81), count: 130)
            for (index, line) in match.5.split(separator: "\n").enumerated() {
                rows[row + index] = String(repeating: ".", count: column) + line + String(repeating: ".", count: 81 - column - line.count)
            }
            return KeyFrame(testDescription: "\(match.1) \(match.2)", pose: Drawings.pose(match.1, Int(match.2)!), rows: rows)
        }
    }()
}

struct CatPictureTests {
    @Test(arguments: KeyFrame.all)
    func letterByLetter(frame: KeyFrame) {
        #expect(CatPicture(frame.pose).rows.map { String(String.UnicodeScalarView($0)) } == frame.rows)
    }

    @Test func noKeyFrameIsMissing() {
        #expect(KeyFrame.all.map(\.testDescription) == [
            "idle 0", "idle 20", "idle 45", "idle 70", "idle 75", "sleep 0", "sleep 30",
            "small 3", "small 8", "small 14", "small 24", "small 32",
            "fat 5", "fat 8", "fat 10", "fat 16", "fat 18", "fat 22", "fat 30", "fat 50",
            "lazy 3", "lazy 12", "lazy 30", "lazy 50", "lazy 58", "lazy 63", "lazy 68",
        ])
    }

    @Test(arguments: Drawings.checksums)
    func everyPictureOfTheReactions(name: String, pose: CatPose, checksum: String) {
        let text = CatPicture(pose).rows.map { String(String.UnicodeScalarView($0)) }.joined(separator: "\n")
        #expect(SHA256.hash(data: Data(text.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined() == checksum)
    }

    @Test func noPictureOfTheReactionsIsMissing() {
        #expect(Drawings.checksums.map(\.pose) == [Verdict.fat, .small, .lazy].flatMap { verdict in
            (0..<CatPose.reaction(to: verdict).count).map { .reaction(verdict, $0) }
        })
    }

    /// The highest Dock ends in row 129. In its last picture the bone reaches row 128, and in the next one it would be below the screen.
    @Test func theBoneFallsOutOfTheScreen() {
        let bones = (0..<88).map { number in
            let rows = CatPicture(.reaction(.lazy, number)).rows
            return rows.indices.filter { rows[$0].contains("W") }
        }
        #expect(bones.indices.filter { !bones[$0].isEmpty } == Array(2...73))
        let fall = bones[65...73].map(\.last!)
        #expect(zip(fall, fall.dropFirst()).allSatisfy(<))
        #expect(fall.last == 128)
    }

    /// Every letter has a color, and what is empty can be seen through.
    @Test(arguments: [CatPose.idle(0), .idle(20), .sleep(0), .reaction(.fat, 30), .reaction(.fat, 50), .reaction(.lazy, 50)])
    func colors(pose: CatPose) throws {
        let picture = CatPicture(pose)
        let image = picture.image
        #expect(image.width == 81 && image.height == 130)
        let some: [Unicode.Scalar: [UInt8]] = ["o": [92, 92, 108], "W": [238, 238, 232], "F": [150, 176, 196], "f": [108, 134, 158], "R": [214, 84, 74]]
        let bytes = [UInt8](try #require(image.dataProvider?.data) as Data)
        for (index, letter) in picture.rows.joined().enumerated() {
            #expect(bytes[4 * index + 3] == (letter == "." ? 0 : 255))
            if let color = some[letter] { #expect(Array(bytes[4 * index..<4 * index + 3]) == color) }
        }
    }
}

struct CatBehaviorTests {
    /// What she does from one moment to another, as her window asks for it. Nobody waits for it, the seconds are only counted.
    func play(_ cat: inout CatBehavior, from start: Double, to end: Double, commits: [(time: Double, verdict: Verdict)] = []) -> [(pose: CatPose, time: Double)] {
        var shown: [(pose: CatPose, time: Double)] = []
        var now = start, commits = commits[...]
        while now < end {
            let (pose, seconds) = cat.next(at: now)
            shown.append((pose, now))
            now += seconds ?? .infinity
            while let commit = commits.first, commit.time < now {
                commits.removeFirst()
                if cat.notice(commit.verdict, written: commit.time) {
                    cat.stop()
                    now = commit.time
                }
            }
        }
        return shown
    }

    func play(from start: Double = 0, to end: Double, lastCommit: Double = 0, isStill: Bool = false,
              commits: [(time: Double, verdict: Verdict)] = []) -> [(pose: CatPose, time: Double)] {
        var cat = CatBehavior(lastCommit: lastCommit, isStill: isStill)
        return play(&cat, from: start, to: end, commits: commits)
    }

    func pictures(_ verdict: Verdict) -> [CatPose] {
        (0..<CatPose.reaction(to: verdict).count).map { .reaction(verdict, $0) }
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

    /// She sleeps again 20 minutes after the commit.
    @Test func aCommitWakesHer() {
        let shown = play(from: 5000, to: 6300, commits: [(5001, .small)])
        let asleep = shown.filter { if case .sleep = $0.pose { true } else { false } }
        #expect(asleep[0].time == 5000)
        #expect((6201...6201.1).contains(asleep[1].time))
    }

    @Test func reduceMotion() {
        let shown = play(to: 100_000, isStill: true)
        #expect(shown.map(\.pose) == [.idle(0), .sleep(0)])
        #expect(shown.map(\.time) == [0, 1200])
    }

    // MARK: Reactions

    /// She sits still, reacts at the moment of the commit, 12 pictures a second, and sits still again.
    @Test(arguments: [Verdict.fat, .small, .lazy])
    func aCommit(verdict: Verdict) {
        let pictures = pictures(verdict)
        let shown = play(to: 12, commits: [(2.5, verdict)])
        #expect(shown.map(\.pose).starts(with: [.idle(0)] + pictures + [.idle(0)]))
        #expect(shown[1].time == 2.5)
        #expect(abs(shown[1 + pictures.count].time - 2.5 - Double(pictures.count) / 12) < 0.001)
    }

    @Test func aCommitDuringAReaction() {
        let shown = play(to: 14, commits: [(1, .fat), (3, .small)])
        #expect(shown.map(\.pose) == [.idle(0)] + pictures(.fat) + pictures(.small) + [.idle(0)])
    }

    @Test func threeCommitsDuringAReaction() {
        let shown = play(to: 15, commits: [(1, .lazy), (2, .fat), (3, .lazy), (4, .small)])
        #expect(shown.map(\.pose) == [.idle(0)] + pictures(.lazy) + pictures(.small) + [.idle(0)])
    }

    /// Half a second with closed eyes, then the reaction. A commit that comes while she wakes up has to wait.
    @Test func aCommitWhileSheSleeps() {
        let shown = play(from: 5000, to: 5016, commits: [(5003, .fat), (5003.2, .small)])
        let wakingUp = [CatPose](repeating: .idle(20), count: 6)
        #expect(shown.map(\.pose) == [.sleep(0), .sleep(24)] + wakingUp + pictures(.fat) + pictures(.small) + [.idle(0)])
        #expect(shown[2].time == 5003)
        #expect(abs(shown[8].time - 5003.5) < 0.001)
    }

    /// In full screen nobody asks for pictures. The newest commit waits until she can be seen again.
    @Test func commitsWhileSheCantBeSeen() {
        var cat = CatBehavior(lastCommit: 0, isStill: false)
        _ = play(&cat, from: 0, to: 3)
        cat.stop()
        for (time, verdict) in [(10.0, Verdict.lazy), (20, .fat)] {
            _ = cat.notice(verdict, written: time)
            cat.stop()
        }
        #expect(play(&cat, from: 300, to: 310).map(\.pose) == pictures(.fat) + [.idle(0)])
    }

    /// She also falls asleep while she can't be seen, so she wakes up first.
    @Test func aCommitAfterALongTimeInFullScreen() {
        var cat = CatBehavior(lastCommit: 0, isStill: false)
        _ = play(&cat, from: 0, to: 3)
        cat.stop()
        _ = cat.notice(.fat, written: 1500)
        #expect(play(&cat, from: 1560, to: 1570).map(\.pose) == [CatPose](repeating: .idle(20), count: 6) + pictures(.fat) + [.idle(0)])
    }

    /// After 10 minutes she still reacts, a second later the commit is old. It only keeps her awake.
    @Test func aCommitThatWaitedTooLong() {
        var cat = CatBehavior(lastCommit: 0, isStill: false)
        _ = cat.notice(.fat, written: 20)
        var later = cat
        #expect(play(&cat, from: 620, to: 621).first?.pose == .reaction(.fat, 0))
        #expect(play(&later, from: 621, to: 1220).allSatisfy { if case .idle = $0.pose { true } else { false } })
    }

    /// She gets hidden in the middle of it, even twice: the reaction starts again later, but not after more than 10 minutes.
    @Test func aReactionThatIsCutOff() {
        var cat = CatBehavior(lastCommit: 0, isStill: false)
        #expect(play(&cat, from: 0, to: 2.95, commits: [(1, .lazy)]).last?.pose == .reaction(.lazy, 23))
        cat.stop()
        var later = cat
        #expect(play(&later, from: 700, to: 705).map(\.pose) == [.idle(0)])
        #expect(play(&cat, from: 100, to: 102.95).last?.pose == .reaction(.lazy, 35))
        cat.stop()
        #expect(play(&cat, from: 200, to: 210).map(\.pose) == pictures(.lazy) + [.idle(0)])
    }

    /// She gets hidden when she already sits again as always: the reaction was seen, and is not played again.
    @Test(arguments: [Verdict.fat, .small, .lazy])
    func hiddenAtTheEndOfAReaction(verdict: Verdict) {
        let sitting = CatPicture(.idle(0)).rows
        let end = pictures(verdict).lastIndex { CatPicture($0).rows != sitting }! + 1
        var cat = CatBehavior(lastCommit: 0, isStill: false)
        #expect(play(&cat, from: 0, to: 1 + (Double(end) + 0.5) / 12, commits: [(1, verdict)]).last?.pose == .reaction(verdict, end))
        cat.stop()
        #expect(play(&cat, from: 100, to: 105).map(\.pose) == [.idle(0)])
    }

    /// A newer commit is played instead, whether it came before or after she was hidden.
    @Test(arguments: [3.0, 50])
    func aNewerCommitAfterACutOffReaction(written: Double) {
        var cat = CatBehavior(lastCommit: 0, isStill: false)
        _ = play(&cat, from: 0, to: 2.95, commits: [(1, .lazy)])
        if written > 3 { cat.stop() }
        _ = cat.notice(.small, written: written)
        cat.stop()
        #expect(play(&cat, from: 100, to: 109).map(\.pose) == pictures(.small) + [.idle(0)])
    }

    @Test func hiddenWhileSheWakesUp() {
        var cat = CatBehavior(lastCommit: 0, isStill: false)
        #expect(play(&cat, from: 5000, to: 5001.2, commits: [(5001, .small)]).last?.pose == .idle(20))
        cat.stop()
        #expect(play(&cat, from: 5010, to: 5011).map(\.pose).starts(with: [CatPose](repeating: .idle(20), count: 6) + [.reaction(.small, 0)]))
    }

    /// One still picture for 3 seconds, also while she sleeps, and then the newest commit that waited.
    @Test func reduceMotionWithCommits() {
        let shown = play(from: 5000, to: 5020, isStill: true, commits: [(5001, .fat), (5002, .lazy), (5003, .small)])
        #expect(shown.map(\.pose) == [.sleep(0), .reaction(.fat, 30), .reaction(.small, 14), .idle(0)])
        #expect(shown.map(\.time) == [5000, 5001, 5004, 5007])
    }

    @Test func reduceMotionAndCutOff() {
        var cat = CatBehavior(lastCommit: 0, isStill: true)
        #expect(play(&cat, from: 0, to: 2, commits: [(1, .lazy)]).last?.pose == .reaction(.lazy, 50))
        cat.stop()
        #expect(play(&cat, from: 100, to: 105).map(\.pose) == [.reaction(.lazy, 50), .idle(0)])
    }
}

@MainActor
struct CatWindowTests {
    func commit(_ message: String = "Add the snail race", written: Double) -> Commit {
        Commit(line: "0 1 A <a> 1798369617 +0200\tcommit: \(message)", written: written)!
    }

    @Test func onlyANewCommitWakesHer() {
        let cat = CatWindow()
        let start = cat.lastCommit
        cat.notice([commit(written: start - 3600)])
        #expect(cat.lastCommit == start)
        cat.notice([commit(written: start + 1), commit(written: start + 3)])
        #expect(cat.lastCommit == start + 3)
    }

    /// The message of the newest commit decides.
    @Test(arguments: [("fix", Verdict.lazy), ("weekly bar fix", .small), ("Explain why there are no numbers", .fat)])
    func verdicts(message: String, verdict: Verdict) {
        let cat = CatWindow()
        cat.notice([commit("Add the snail race", written: cat.lastCommit), commit("wip", written: cat.lastCommit), commit(message, written: cat.lastCommit)])
        var behavior = cat.behavior
        #expect(behavior.next(at: cat.lastCommit).pose == .reaction(verdict, 0))
    }

    /// The panel shows the newest commit, also when an older one is noticed after it.
    @Test func theLastCommit() {
        let cat = CatWindow()
        #expect(cat.judged == nil)
        let now = cat.lastCommit
        cat.notice([commit("Add the snail race", written: now), commit("fix", written: now + 5)])
        cat.notice([commit("weekly bar fix", written: now - 60)])
        #expect(cat.judged?.message == "fix")
        #expect(cat.judged?.verdict == .lazy)
        #expect(cat.judged?.written == now + 5)
    }

    /// The eyes in the menu bar close 20 minutes after the last commit and open with the next one, also while she can't be seen.
    @Test func herEyesInTheMenuBar() async throws {
        let cat = CatWindow()
        #expect(!cat.isAsleep)
        cat.lastCommit = Date.now.timeIntervalSince1970 - 20 * 60 + 0.5
        #expect(!cat.isAsleep)
        try await Task.sleep(for: .seconds(1))
        #expect(cat.isAsleep)
        cat.notice([commit(written: Date.now.timeIntervalSince1970)])
        #expect(!cat.isAsleep)
    }

    /// A commit just before she falls asleep: the old alarm must not close her eyes.
    @Test func aCommitJustBeforeSheFallsAsleep() async throws {
        let cat = CatWindow()
        cat.lastCommit = Date.now.timeIntervalSince1970 - 20 * 60 + 0.5
        cat.notice([commit(written: Date.now.timeIntervalSince1970)])
        try await Task.sleep(for: .seconds(1))
        #expect(!cat.isAsleep)
    }

    /// Her windows meet at the top edge of the Dock and end at the bottom of the screen, for a small and a high Dock.
    /// Drawn one below the other they give the whole picture, and no row is missing at the edge.
    @Test(arguments: [CatPose.idle(0), .idle(75), .sleep(0), .reaction(.lazy, 72)], [35.0, 63, 92, 155])
    func twoWindows(pose: CatPose, dock: Double) throws {
        let cat = CatWindow()
        cat.place(at: NSPoint(x: 444, y: -124 + dock), bottom: -124)
        #expect(cat.body.frame == NSRect(x: 444, y: -124 + dock, width: 162, height: 104))
        #expect(cat.tail.frame == NSRect(x: 444, y: -124, width: 162, height: dock))
        #expect(cat.body.level.rawValue < CGWindowLevelForKey(.dockWindow) && cat.tail.level.rawValue > CGWindowLevelForKey(.dockWindow))
        #expect(cat.body.ignoresMouseEvents && cat.tail.ignoresMouseEvents)

        let picture = CatPicture(pose)
        var rows: [String] = []
        for panel in [cat.body, cat.tail] {
            let layer = try #require(panel.contentView?.layer)
            layer.contents = picture.image
            // Half the size, so that one letter is one point. Outside of a window macOS smooths what it makes larger.
            let height = layer.bounds.height / 2, count = Int(height.rounded(.up))
            let context = try #require(CGContext(data: nil, width: 81, height: count, bitsPerComponent: 8, bytesPerRow: 4 * 81,
                                                 space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            // The bottom of the screen can cut a row in half.
            context.translateBy(x: 0, y: Double(count) - height)
            context.scaleBy(x: 0.5, y: 0.5)
            layer.render(in: context)
            let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
            for row in 0..<count {
                rows.append((0..<81).map { bytes[4 * (81 * row + $0) + 3] == 0 ? "." : "#" }.joined())
            }
        }
        #expect(rows == picture.rows.prefix(rows.count).map { $0.map { $0 == "." ? "." : "#" }.joined() })
        #expect(rows.count == 52 + Int((dock / 2).rounded(.up)))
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
