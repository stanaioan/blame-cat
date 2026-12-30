//
//  BlameTests.swift
//  BlameTests
//
//  Created by Stana ioan on 30/12/2026.
//

import Testing
@testable import Blame

/// A Dock measured by hand in pictures.
struct Measured: CustomTestStringConvertible {
    let testDescription: String
    var tile: Double
    var github = true
    var unpinned: [String] = []
    var folders: [String] = []
    var showsRecents = true
    var screenWidth = 1470.0
    /// The real middle of the icon, from the left edge of the screen, and the real height of the Dock.
    let x, height: Double
}

struct DockLayoutTests {
    static let apps = ["pinned1", DockLayout.github] + (2...8).map { "pinned\($0)" }

    static func tiles(_ ids: [String]) -> [[String: Any]] {
        ids.map { ["tile-data": ["bundle-identifier": $0]] }
    }

    /// The middle of the icon on a screen 1470 points wide.
    func x(_ settings: [String: Any], running: [String] = []) -> Double {
        735 + DockLayout(settings: settings, running: running, screenWidth: 1470).offset
    }

    func layout(_ dock: Measured) -> DockLayout {
        DockLayout(settings: ["tilesize": dock.tile,
                              "persistent-apps": Self.tiles(Self.apps.filter { dock.github || $0 != DockLayout.github }),
                              "persistent-others": dock.folders.map { ["tile-data": ["file-label": $0]] },
                              "recent-apps": Self.tiles(dock.unpinned.suffix(3)),
                              "show-recents": dock.showsRecents],
                   running: [DockLayout.finder, "pinned1", "pinned5"] + dock.unpinned, screenWidth: dock.screenWidth)
    }

    @Test(arguments: [
        Measured(testDescription: "as it was", tile: 67, x: 506.5, height: 92),
        Measured(testDescription: "one more app", tile: 67, unpinned: ["calculator"], x: 454.5, height: 92),
        Measured(testDescription: "size 57", tile: 57, x: 538.5, height: 82),
        Measured(testDescription: "size 54", tile: 54, unpinned: ["calculator"], x: 506, height: 79),
        Measured(testDescription: "largest", tile: 128, unpinned: ["calculator"], x: 341.5, height: 120),
        Measured(testDescription: "largest, two more apps, measured twice", tile: 128, unpinned: ["calculator", "textedit"], x: 320.5, height: 114),
        Measured(testDescription: "size 44", tile: 44, unpinned: ["calculator", "textedit"], x: 530, height: 63),
        Measured(testDescription: "magnification on", tile: 44, unpinned: ["calculator", "textedit", "settings"], x: 507, height: 63),
        Measured(testDescription: "without GitHub Desktop", tile: 44, github: false, unpinned: ["calculator", "textedit", "settings"], x: 438, height: 63),
        Measured(testDescription: "largest, four more apps", tile: 128, github: false, unpinned: ["calculator", "textedit", "settings", "chess"], x: 125.5, height: 109),
        Measured(testDescription: "size 47", tile: 47, screenWidth: 1920, x: 801.5, height: 66),
        Measured(testDescription: "size 48, a Dock that was never changed", tile: 48, showsRecents: false, screenWidth: 1920, x: 792, height: 73),
        Measured(testDescription: "size 49", tile: 49, screenWidth: 1920, x: 789.5, height: 74),
        Measured(testDescription: "size 50", tile: 50, screenWidth: 1920, x: 786, height: 75),
        Measured(testDescription: "Downloads folder", tile: 50, folders: ["Downloads"], screenWidth: 1920, x: 759, height: 75),
        Measured(testDescription: "recent apps off", tile: 50, unpinned: ["settings"], folders: ["Downloads"], showsRecents: false, screenWidth: 1920, x: 732, height: 75),
        Measured(testDescription: "second display", tile: 69, screenWidth: 1920, x: 724.5, height: 94),
        Measured(testDescription: "second display, largest", tile: 128, screenWidth: 1920, x: 528, height: 155),
        Measured(testDescription: "second display, largest, two more apps", tile: 128, unpinned: ["calculator", "textedit"], screenWidth: 1920, x: 420, height: 143),
    ])
    func measured(dock: Measured) {
        #expect(abs(dock.screenWidth / 2 + layout(dock).offset - dock.x) <= 1)
        #expect(abs(layout(dock).height - dock.height) <= 1)
    }

    @Test(arguments: [
        Measured(testDescription: "one window minimized", tile: 67, x: 470.5, height: 92),
        Measured(testDescription: "one more app, its window minimized", tile: 67, unpinned: ["calculator"], x: 419.5, height: 92),
    ])
    func minimizedWindow(dock: Measured) {
        withKnownIssue("Minimized windows are in no setting") {
            #expect(abs(dock.screenWidth / 2 + layout(dock).offset - dock.x) <= 4)
        }
    }

    @Test func githubFirstAndLast() {
        // Size 50: a step is 54 and a separator 23.5.
        #expect(x(["tilesize": 50.0, "persistent-apps": Self.tiles([DockLayout.github, "a", "b"])]) == 735 - (2 * 54 + 23.5) / 2)
        #expect(x(["tilesize": 50.0, "persistent-apps": Self.tiles(["a", "b", DockLayout.github])]) == 735 + (2 * 54 - 23.5) / 2)
    }

    @Test func missingSettings() {
        // Finder, a separator and the Trash, with the default size of 48: a step is 52.
        let layout = DockLayout(settings: [:], running: [], screenWidth: 1470)
        #expect(abs(layout.offset + (52 + 22.56) / 2) < 0.001)
        #expect(layout.height == 48 + 25)
    }

    @Test func manyAppsShrinkTheDock() {
        let many = (0..<60).map { "app\($0)" }
        let layout = DockLayout(settings: ["tilesize": 64.0, "persistent-apps": Self.tiles(many)], running: [], screenWidth: 1470)
        // Finder is still on the screen, and one icon width is free next to it.
        let icon = layout.height - 19
        #expect(icon < 64)
        #expect(abs(735 + layout.offset - icon * 1.5) < 0.001)
    }

    @Test func tinyDock() {
        let layout = DockLayout(settings: ["tilesize": 16.0, "persistent-apps": Self.tiles(["a"])], running: [], screenWidth: 1470)
        #expect(layout.offset == -(2 * 18 + 0.47 * 16) / 2)
    }

    @Test func recentApps() {
        let dock: [String: Any] = ["persistent-apps": Self.tiles(Self.apps), "recent-apps": Self.tiles(["a", "b", "c"])]
        // Already in the Dock: nothing moves.
        #expect(x(dock, running: ["a", "pinned8"]) == x(dock))
        // Three new apps replace the old ones, a fourth makes the Dock longer.
        #expect(x(dock, running: ["d", "e", "f"]) == x(dock))
        #expect(x(dock, running: ["d", "e", "f", "g"]) == x(dock) - 26)
        // GitHub Desktop is not pinned but running: above its icon, not above Finder.
        let unpinned: [String: Any] = ["persistent-apps": Self.tiles(["a"]), "recent-apps": Self.tiles([DockLayout.github])]
        #expect(x(unpinned, running: [DockLayout.github]) > 735)
    }

    @Test @MainActor func showsNothingWhileTesting() {
        #expect(BlameApp.isTesting)
    }
}
