import Foundation

/// Where GitHub Desktop's icon stands in the Dock, or Finder's if GitHub Desktop is not there.
///
/// Calculated from the Dock's settings and the running apps. The numbers were measured on macOS 27.
/// The Dock is centered, so only what stands left and right of the icon matters.
/// Minimized windows are in no setting: each one puts the icon half a step off, unless they minimize into their app.
nonisolated struct DockLayout {
    static let finder = "com.apple.finder"
    static let github = "com.github.GitHubClient"

    /// The gap between two icons, and how much higher than an icon the Dock is, for icons from this size up.
    private static let spacings: [(from: Double, gap: Double, extra: Double)] = [
        // 123 is a guess: the change is somewhere between 118 and 128, and this is the middle.
        (from: 123, gap: 6, extra: 27),
        (from: 48, gap: 4, extra: 25),
        (from: 0, gap: 2, extra: 19),
    ]

    /// Points from the middle of the screen to the middle of the icon.
    let offset: Double
    /// Points from the bottom of the screen to the top edge of the Dock.
    let height: Double

    /// - Parameters:
    ///   - settings: from com.apple.dock. A setting that was never changed can be missing.
    ///   - running: bundle ids of the running apps that have an icon in the Dock.
    init(settings: [String: Any], running: [String], screenWidth: Double) {
        let setting = settings["tilesize"] as? Double ?? 48
        let pinned = Self.ids(settings["persistent-apps"])
        let others = Self.ids(settings["persistent-others"])

        let separator = "|"
        var row = [Self.finder] + pinned
        let unpinned = running.filter { $0 != Self.finder && !pinned.contains($0) }
        if settings["show-recents"] as? Bool ?? true {
            let recent = Self.ids(settings["recent-apps"]).filter { $0 != Self.finder && !pinned.contains($0) }
            var section = unpinned.filter { !recent.contains($0) } + recent
            // Apps that are no longer running only fill the section up to 3.
            while section.count > 3, let old = section.firstIndex(where: { !unpinned.contains($0) }) {
                section.remove(at: old)
            }
            if !section.isEmpty { row += [separator] + section }
        } else {
            row += unpinned
        }
        row += [separator] + others + ["trash"]

        let separators = Double(row.count { $0 == separator })
        let icons = Double(row.count) - separators
        var tile = setting, gap = 0.0, extra = 0.0
        for spacing in Self.spacings {
            (_, gap, extra) = spacing
            // A Dock that is too wide shrinks until 3 icon widths are left:
            // one is free on each side of the screen, and one is half of the first and half of the last icon.
            tile = min(setting, (screenWidth - (icons - 1) * gap) / (icons + 2 + 0.47 * separators))
            if tile >= spacing.from { break }
        }

        func width(_ items: ArraySlice<String>) -> Double {
            items.reduce(0) { $0 + ($1 == separator ? 0.47 * tile : tile + gap) }
        }
        let icon = row.firstIndex(of: Self.github) ?? 0
        offset = (width(row[..<icon]) - width(row[(icon + 1)...])) / 2
        height = tile + extra
    }

    private static func ids(_ tiles: Any?) -> [String] {
        (tiles as? [[String: Any]] ?? []).map {
            ($0["tile-data"] as? [String: Any])?["bundle-identifier"] as? String ?? "?"
        }
    }
}
