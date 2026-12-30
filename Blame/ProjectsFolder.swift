import AppKit

/// The folder with the user's projects. The app may only read it, also after it starts again.
@Observable
final class ProjectsFolder {
    /// For the menu: the name of the folder, or what is wrong with it. Nothing if no folder was ever chosen.
    private(set) var title: String?

    private let defaults: UserDefaults
    private let onCommits: @MainActor ([Commit]) -> Void
    private var folder: URL?
    private var reader: CommitReader?

    init(defaults: UserDefaults = .standard, onCommits: @escaping @MainActor ([Commit]) -> Void) {
        self.defaults = defaults
        self.onCommits = onCommits
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        remember(url)
        open()
    }

    func remember(_ url: URL) {
        // Without a bookmark there is still something to open, so that the menu says what is wrong.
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
        title = nil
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
