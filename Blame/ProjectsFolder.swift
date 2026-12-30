import AppKit

/// The folder with the user's projects. The app may only read it, also after it starts again.
@Observable
final class ProjectsFolder {
    private static let noFolder = "No projects folder yet"
    /// For the panel: the name of the folder, or what is wrong with it.
    private(set) var title = noFolder
    /// Whether the title is the name of a folder.
    var isWatching: Bool { title == folder?.lastPathComponent }

    private let defaults: UserDefaults
    private let onCommits: @MainActor ([Commit]) -> Void
    private var folder: URL?
    private var reader: CommitReader?
    /// The folder window, while it is open.
    private var window: NSOpenPanel?

    init(defaults: UserDefaults = .standard, onCommits: @escaping @MainActor ([Commit]) -> Void) {
        self.defaults = defaults
        self.onCommits = onCommits
    }

    /// Whether the folder window opens by itself. Yes only once, ever, and only if no folder was ever chosen.
    func asksAtStart() -> Bool {
        guard defaults.object(forKey: "folder") == nil, !defaults.bool(forKey: "hasAsked") else { return false }
        defaults.set(true, forKey: "hasAsked")
        return true
    }

    /// Opens the folder window. It does not wait for an answer: with runModal the panel would not work meanwhile, not even Quit.
    func choose(closed: @escaping () -> Void = {}) {
        NSApp.activate()
        if let window { return window.makeKeyAndOrderFront(nil) }
        let window = NSOpenPanel()
        window.canChooseFiles = false
        window.canChooseDirectories = true
        window.message = "Choose the folder with your projects. Blame only looks at commit messages, and nothing leaves your Mac."
        window.prompt = "Choose"
        self.window = window
        window.begin { [self] response in
            self.window = nil
            guard response == .OK, let url = window.url else { return closed() }
            remember(url)
            open()
        }
    }

    #if DEBUG
    /// What a new user sees. The folder stays, and the panel shows it again when the window is closed.
    func showFirstStart() {
        guard window == nil else { return choose() }
        let old = title
        title = Self.noFolder
        choose { [self] in title = old }
    }
    #endif

    func remember(_ url: URL) {
        // Without a bookmark there is still something to open, so that the panel says what is wrong.
        let bookmark = try? url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess])
        defaults.set(bookmark ?? Data(), forKey: "folder")
    }

    func open() {
        close()
        guard let bookmark = defaults.data(forKey: "folder") else { return }
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [.withSecurityScope, .withoutUI, .withoutMounting], bookmarkDataIsStale: &isStale),
              url.startAccessingSecurityScopedResource() else {
            title = "Choose the folder again"
            return
        }
        if isStale { remember(url) }
        folder = url
        title = url.lastPathComponent

        let reader = CommitReader(folder: url, onCommits: onCommits) { [weak self] in self?.open() }
        self.reader = reader
        Task { await reader.start() }
    }

    private func close() {
        title = Self.noFolder
        if let reader, let folder {
            Task {
                await reader.stop()
                folder.stopAccessingSecurityScopedResource()
            }
        }
        reader = nil
        folder = nil
    }
}
