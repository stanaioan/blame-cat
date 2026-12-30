import AppKit
import ServiceManagement
import SwiftUI

// Draws the pictures for the README. The cat, the fish, the bone and the panel are the app's own, the rest is invented.
//   gif <name> <path>     all pictures of a loop (path.rgba), their size (path.size) and their colors (path.colors)
//   same <a> <b>          compares the pictures with those that came out of the GIF
//   panel <file>          the panel after a lazy commit

// MARK: What happens

/// One picture of a loop, 12 a second.
struct Shot: Hashable {
    var pose = CatPose.idle(0)
    /// The terminal line, as far as it is typed.
    var line: String?
    var isDone = false
}

func sits(_ count: Int) -> [Shot] { .init(repeating: Shot(), count: count) }

func moves(_ pictures: Range<Int>) -> [Shot] { pictures.map { Shot(pose: .idle($0)) } }

/// Someone commits, and meanwhile she does one of her short movements. The line is gone before something falls.
func types(_ message: String, _ movement: Range<Int>) -> [Shot] {
    let command = "git commit -m \"\(message)\""
    let typed = [0, 0, 0, 0] + Array(stride(from: 2, to: command.count, by: 2)) + [Int](repeating: command.count, count: 5)
    var shots = typed.map { Shot(line: String(command.prefix($0))) } + [Shot](repeating: Shot(line: command, isDone: true), count: 8)
    for (index, number) in movement.enumerated() { shots[index + 4].pose = .idle(number) }
    return shots + sits(3)
}

func reacts(to message: String) -> [Shot] {
    let verdict = Verdict(message: message)
    return (0..<CatPose.reaction(to: verdict).count).map { Shot(pose: .reaction(verdict, $0)) }
}

let good = "Explain why the cat is angry"
let loops: [String: [Shot]] = [
    "hero": sits(12) + types("fix", CatPose.blink) + reacts(to: "fix") + sits(12) + types(good, CatPose.look) + reacts(to: good)
        + sits(12) + moves(CatPose.swing) + sits(6),
    "fat": sits(12) + reacts(to: good) + sits(12),
    "small": sits(12) + reacts(to: "fix login") + sits(12),
    "bone": sits(12) + reacts(to: "fix") + sits(12),
    "asleep": (0..<48).map { Shot(pose: .sleep($0)) },
]

// MARK: The Dock and the terminal

/// The Dock begins 415 points below the top, and that is row 83 of the scene.
let dockRow = 83
/// The middle of the icon with the branch.
let iconColumn = 142

func drawDock(_ context: CGContext) {
    context.addPath(CGPath(roundedRect: CGRect(x: 120, y: 415, width: 760, height: 124), cornerWidth: 34, cornerHeight: 34, transform: nil))
    context.setFillColor(color(236, 232, 244, 0.42))
    context.fillPath()
    for (index, icon) in icons.enumerated() {
        context.saveGState()
        context.translateBy(x: Double(136 + 106 * index), y: 431)
        context.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 92, height: 92), cornerWidth: 21, cornerHeight: 21, transform: nil))
        context.setFillColor(icon.color)
        context.fillPath()
        icon.draw(Pen(context: context))
        context.restoreGState()
    }
}

/// Draws the simple shapes on the icons, which are 92 x 92.
struct Pen {
    let context: CGContext
    static let white = color(255, 255, 255)

    func bar(_ left: Double, _ top: Double, _ right: Double, _ bottom: Double, _ color: CGColor = white) {
        context.setFillColor(color)
        context.addPath(CGPath(roundedRect: CGRect(x: left, y: top, width: right - left, height: bottom - top), cornerWidth: 3, cornerHeight: 3, transform: nil))
        context.fillPath()
    }

    func oval(_ left: Double, _ top: Double, _ right: Double, _ bottom: Double) {
        context.setFillColor(Self.white)
        context.fillEllipse(in: CGRect(x: left, y: top, width: right - left, height: bottom - top))
    }

    func shape(_ points: [(Double, Double)], _ color: CGColor = white) {
        context.setFillColor(color)
        context.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        context.fillPath()
    }

    func line(_ points: [(Double, Double)], width: Double = 6, _ color: CGColor = white, join: CGLineJoin = .round) {
        context.setStrokeColor(color)
        context.setLineWidth(width)
        context.setLineJoin(join)
        context.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        context.strokePath()
    }
}

let icons: [(color: CGColor, draw: (Pen) -> Void)] = [
    // Notes
    (color(247, 214, 96), { pen in
        for (y, width) in [(28.0, 48.0), (42, 48), (56, 30)] { pen.bar(22, y, 22 + width, y + 6, color(150, 120, 30)) }
    }),
    // A chat
    (color(104, 196, 124), { pen in
        pen.oval(18, 22, 74, 64)
        pen.shape([(30, 56), (26, 74), (46, 62)])
    }),
    // A calendar
    (color(244, 244, 246), { pen in
        pen.bar(18, 20, 74, 32, color(222, 92, 84))
        for x in [20.0, 34, 48, 62] { for y in [42.0, 54, 66] { pen.bar(x, y, x + 8, y + 7, color(150, 154, 164)) } }
    }),
    // A terminal
    (color(38, 40, 48), { pen in
        pen.line([(22, 30), (38, 44), (22, 58)], width: 7, color(120, 220, 150))
        pen.bar(44, 56, 68, 62)
    }),
    // Music
    (color(232, 104, 128), { pen in
        pen.oval(22, 54, 42, 70)
        pen.oval(52, 48, 72, 64)
        pen.line([(39, 62), (39, 28), (69, 22), (69, 56)], join: .miter)
    }),
    // A branch
    (color(122, 96, 200), { pen in
        pen.line([(34, 28), (34, 64)])
        pen.line([(60, 34), (60, 42), (36, 54)])
        for (x, y) in [(34.0, 24.0), (34, 68), (60, 30)] { pen.oval(x - 8, y - 8, x + 8, y + 8) }
    }),
    // The trash
    (color(214, 218, 226), { pen in
        let gray = color(120, 126, 140)
        pen.shape([(28, 34), (64, 34), (59, 74), (33, 74)], gray)
        pen.bar(24, 24, 68, 30, gray)
        pen.bar(40, 18, 52, 26, gray)
        for x in [39.0, 46, 53] { pen.line([(x, 42), (x, 66)], width: 3, color(200, 204, 214)) }
    }),
]

func drawTerminal(_ shot: Shot, _ context: CGContext) {
    guard let line = shot.line else { return }
    context.addPath(CGPath(roundedRect: CGRect(x: 100, y: 42, width: 800, height: 62), cornerWidth: 14, cornerHeight: 14, transform: nil))
    context.setFillColor(color(24, 24, 30))
    context.fillPath()

    /// - Returns: where the text ends.
    func write(_ text: String, x: Double, _ color: CGColor) -> Double {
        let font = NSFont(name: "Menlo", size: 25)!
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .init(kCTForegroundColorAttributeName as String): color]))
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(x: x, y: 82)
        CTLineDraw(line, context)
        return x + CTLineGetTypographicBounds(line, nil, nil, nil)
    }
    let green = color(120, 220, 150)
    _ = write("$", x: 126, green)
    let end = write(line, x: 156, color(240, 240, 244))
    if shot.isDone {
        Pen(context: context).line([(848, 74), (857, 84), (874, 62)], width: 5, green)
    } else {
        context.setFillColor(color(200, 200, 208))
        context.fill(CGRect(x: end.rounded() + 2, y: 59, width: 12, height: 28))
    }
}

/// Which pixels are inside the round corners.
func inside(_ stage: Stage) -> [Bool] {
    var picture = [UInt8](repeating: 0, count: 4 * stage.width * stage.height)
    picture.withUnsafeMutableBytes {
        let context = CGContext(data: $0.baseAddress, width: stage.width, height: stage.height, bitsPerComponent: 8, bytesPerRow: 4 * stage.width,
                                space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: stage.width, height: stage.height), cornerWidth: stage.corner, cornerHeight: stage.corner, transform: nil))
        context.fillPath()
    }
    return stride(from: 3, to: picture.count, by: 4).map { picture[$0] >= 128 }
}

// MARK: Making a loop

func makeLoop(_ name: String, _ path: String) throws {
    let shots = loops[name]!, stage = name == "hero" ? Stage() : .part
    let inside = inside(stage)
    var empty = landscape(stage)
    stage.draw(into: &empty, drawDock)

    func picture(_ shot: Shot) -> [UInt8] {
        var picture = empty
        stage.put(shot.pose, into: &picture, column: iconColumn, row: dockRow)
        stage.draw(into: &picture) { drawTerminal(shot, $0) }
        return picture
    }
    func key(_ picture: UnsafeBufferPointer<UInt8>, _ pixel: Int) -> Int {
        Int(picture[4 * pixel]) << 16 | Int(picture[4 * pixel + 1]) << 8 | Int(picture[4 * pixel + 2])
    }
    func distance(_ a: Int, _ b: Int) -> Int {
        [16, 8, 0].reduce(0) { sum, shift in
            let step = (a >> shift & 255) - (b >> shift & 255)
            return sum + step * step
        }
    }

    // A GIF has at most 256 colors: first the most frequent ones exactly, then always the one that is furthest from all of them.
    // Two are left for the corners and for what does not change from one picture to the next.
    var counts = [Int](repeating: 0, count: 1 << 24)
    for shot in Set(shots) {
        picture(shot).withUnsafeBufferPointer { picture in
            for pixel in inside.indices where inside[pixel] { counts[key(picture, pixel)] += 1 }
        }
    }
    let all = counts.indices.filter { counts[$0] > 0 }.sorted { (counts[$0], $0) > (counts[$1], $1) }
    var colors = Array(all.prefix(150))
    var errors = all.map { color in colors.map { distance($0, color) }.min()! }
    while colors.count < 254, let next = errors.indices.max(by: { errors[$0] < errors[$1] }), errors[next] > 0 {
        colors.append(all[next])
        for index in all.indices { errors[index] = min(errors[index], distance(all[next], all[index])) }
    }
    var nearest = [Int: Int]()
    for color in all { nearest[color] = colors.min { distance($0, color) < distance($1, color) }! }

    FileManager.default.createFile(atPath: path + ".rgba", contents: nil)
    let file = FileHandle(forWritingAtPath: path + ".rgba")!
    for shot in shots {
        var picture = picture(shot)
        picture.withUnsafeMutableBufferPointer { picture in
            var last = -1, new = -1
            for pixel in inside.indices {
                if inside[pixel] {
                    let color = key(UnsafeBufferPointer(picture), pixel)
                    if color != last { (last, new) = (color, nearest[color]!) }
                } else {
                    (last, new) = (-1, 0xFF00FF)
                }
                (picture[4 * pixel], picture[4 * pixel + 1], picture[4 * pixel + 2]) = (UInt8(new >> 16), UInt8(new >> 8 & 255), UInt8(new & 255))
            }
        }
        try file.write(contentsOf: picture)
    }

    let table = colors + [Int](repeating: colors[0], count: 254 - colors.count) + [0xFF00FF]
    try Data(table.flatMap { [UInt8($0 >> 16), UInt8($0 >> 8 & 255), UInt8($0 & 255), 255] } + [0, 0, 0, 0]).write(to: URL(filePath: path + ".colors"))
    try "\(stage.width)x\(stage.height)".write(toFile: path + ".size", atomically: true, encoding: .utf8)
    print("\(name): \(all.count) colors, the largest error of one is \(Int(Double(errors.max()!).squareRoot().rounded())) of 441")
}

/// Magenta in the first file stands for see-through in the second.
func compare(_ first: String, _ second: String) throws {
    let a = try Data(contentsOf: URL(filePath: first), options: .alwaysMapped), b = try Data(contentsOf: URL(filePath: second), options: .alwaysMapped)
    guard a.count == b.count else { fatalError("not the same number of pictures") }
    let different = a.withUnsafeBytes { a in
        b.withUnsafeBytes { b in
            stride(from: 0, to: a.count, by: 4).count { index in
                let isClear = a[index] == 255 && a[index + 1] == 0 && a[index + 2] == 255
                return isClear ? b[index + 3] != 0 : (0..<4).contains { a[index + $0] != b[index + $0] }
            }
        }
    }
    guard different == 0 else { fatalError("\(different) pixels are different in the GIF") }
    print("  every pixel is as it was drawn")
}

// MARK: The panel

final class LoginIsOn: LoginItemService {
    let status = SMAppService.Status.enabled
    func register() {}
    func unregister() {}
}

/// Remembers the folder only in memory.
nonisolated final class NoSettings: UserDefaults, @unchecked Sendable {
    private var folder: Data?
    override func set(_ value: Any?, forKey key: String) { folder = value as? Data }
    override func data(forKey key: String) -> Data? { folder }
}

func makePanel(_ file: String) throws {
    let parent = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString), folder = parent.appending(path: "Developer")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: parent) }

    let cat = CatWindow(), projects = ProjectsFolder(defaults: NoSettings(), onCommits: cat.notice), login = LoginItem(service: LoginIsOn())
    projects.remember(folder)
    projects.open()
    login.refresh()
    let now = Date.now.timeIntervalSince1970
    cat.notice([Commit(line: "0 1 A <a> \(Int(now)) +0200\tcommit: fix", written: now)!])
    guard projects.isWatching, login.isOn, cat.judged?.verdict == .lazy else { fatalError("the panel does not show what it should") }

    // The round corners and the thin edge are from macOS, so they are drawn here.
    let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
    let renderer = ImageRenderer(content: Panel(cat: cat, projects: projects, login: login)
        .clipShape(shape).overlay(shape.strokeBorder(.white.opacity(0.12), lineWidth: 1)))
    renderer.scale = 2
    let picture = NSBitmapImageRep(cgImage: renderer.cgImage!.copy(colorSpace: sRGB)!)
    let data = picture.representation(using: .png, properties: [:])!
    try data.write(to: URL(filePath: file))
    print("panel.png: \(picture.pixelsWide) x \(picture.pixelsHigh), \(data.count / 1000) KB")
}

let arguments = CommandLine.arguments
NSApplication.shared.setActivationPolicy(.prohibited)
switch arguments[1] {
case "gif": try makeLoop(arguments[2], arguments[3])
case "same": try compare(arguments[2], arguments[3])
default: try makePanel(arguments[2])
}
