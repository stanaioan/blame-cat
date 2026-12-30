import CoreGraphics
import Foundation
import Testing
@testable import Blame

struct CommitTests {
    static let start = "\(String(repeating: "0", count: 40)) aac4cb4024adbddf1b598735f2fdbaea38573bbc Ana Pop <ana@example.com> 1798369617 +0200"

    @Test(arguments: [
        ("commit: Add the snail race", "Add the snail race"),
        ("commit (initial): first", "first"),
        ("commit (amend): better", "better"),
        ("commit:", ""),
        ("commit (amend):", ""),
        ("commit: commit: twice", "commit: twice"),
        ("commit: a\ttab, a \r and > 5 +0200", "a\ttab, a \r and > 5 +0200"),
        ("commit: \u{301}accent first", "\u{301}accent first"),
    ])
    func counts(entry: String, message: String) {
        let commit = Commit(line: Self.start + "\t" + entry, written: 0)
        #expect(commit?.message == message)
        #expect(commit?.time == 1798369617)
    }

    @Test(arguments: [
        "commit (merge): Merge branch 'snail'", "merge snail: Fast-forward", "checkout: moving from main to snail",
        "reset: moving to HEAD~1", "revert: Revert \"Add\"", "cherry-pick: Add", "rebase (pick): Add", "rebase (finish): returning to refs/heads/main",
        "pull: Fast-forward", "clone: from https://example.com/a.git", "commit", "commit (new): Add", "commit:Add", "Commit: Add", "",
        "checkout: moving from x> 5 +0200\tcommit: Add",
    ])
    func doesNotCount(entry: String) {
        #expect(Commit(line: Self.start + "\t" + entry, written: 0) == nil)
    }

    @Test func notALine() {
        #expect(Commit(line: Self.start, written: 0) == nil)
        #expect(Commit(line: "", written: 0) == nil)
        #expect(Commit(line: "commit: Add", written: 0) == nil)
    }
}

/// A folder with projects that a reader watches. The tests write the logs as git does.
@MainActor
final class Watched {
    let folder: URL
    private(set) var commits: [Commit] = []
    var messages: [String] { commits.map(\.message) }
    private(set) var moves = 0
    private var reader: CommitReader?

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    func start(in path: String = "") async {
        let reader = CommitReader(folder: folder.appending(path: path)) { self.commits += $0 } onMove: { self.moves += 1 }
        self.reader = reader
        await reader.start()
    }

    func stop() async throws {
        await reader?.stop()
        try? FileManager.default.removeItem(at: folder)
    }

    func log(_ project: String) -> URL {
        folder.appending(path: project).appending(path: ".git/logs/HEAD")
    }

    static func line(_ entry: String, ago: Double = 0) -> String {
        "0000000 1111111 Ana Pop <ana@example.com> \(Int(Date.now.timeIntervalSince1970 - ago)) +0200\t\(entry)\n"
    }

    func append(_ text: String, to log: URL) throws {
        try FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        let file = open(log.path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
        write(file, text, text.utf8.count)
        close(file)
    }

    /// Long enough for the event and a slow Mac.
    func wait(_ seconds: Double = 3) async throws {
        try await Task.sleep(for: .seconds(seconds))
    }
}

@MainActor
struct CommitReaderTests {
    /// Writes the logs, starts the reader, does something, and gives the messages that came.
    func messages(_ logs: [String: String] = ["a": Watched.line("commit: old", ago: 100)], in path: String = "",
                  after change: (Watched) async throws -> Void) async throws -> [String] {
        let watched = try Watched()
        for (project, text) in logs { try watched.append(text, to: watched.log(project)) }
        await watched.start(in: path)
        try await change(watched)
        try await watched.wait()
        try await watched.stop()
        return watched.messages
    }

    @Test func nothingAtLaunch() async throws {
        #expect(try await messages(["a": Watched.line("commit: old", ago: 1)]) { _ in } == [])
    }

    @Test func newCommit() async throws {
        #expect(try await messages { try $0.append(Watched.line("commit: new"), to: $0.log("a")) } == ["new"])
    }

    @Test func emptyMessage() async throws {
        #expect(try await messages { try $0.append(Watched.line("commit:"), to: $0.log("a")) } == [""])
    }

    /// The time in the line is from before the editor was opened, but the line itself is new.
    @Test func writtenInAnEditor() async throws {
        #expect(try await messages {
            try await $0.wait(10)
            try $0.append(Watched.line("commit: new", ago: 9), to: $0.log("a"))
        } == ["new"])
    }

    @Test func checkout() async throws {
        #expect(try await messages { try $0.append(Watched.line("checkout: moving from a to b"), to: $0.log("a")) } == [])
    }

    @Test func folderIsOneProject() async throws {
        #expect(try await messages(in: "a") { try $0.append(Watched.line("commit: new"), to: $0.log("a")) } == ["new"])
    }

    @Test func deepProject() async throws {
        #expect(try await messages(["clients/b/site": Watched.line("commit: old", ago: 100)]) {
            try $0.append(Watched.line("commit: deep"), to: $0.log("clients/b/site"))
        } == ["deep"])
    }

    @Test func worktree() async throws {
        #expect(try await messages {
            let log = $0.folder.appending(path: "a/.git/worktrees/snail/logs/HEAD")
            try $0.append(Watched.line("commit: in a worktree"), to: log)
        } == ["in a worktree"])
    }

    @Test(arguments: ["a/.git/logs/refs/heads/main", "a/logs/HEAD", "a/.git/modules/b/logs/HEAD", "a/.git/logs/HEAD.lock"])
    func otherFile(path: String) async throws {
        #expect(try await messages { try $0.append(Watched.line("commit: no"), to: $0.folder.appending(path: path)) } == [])
    }

    @Test func amend() async throws {
        #expect(try await messages {
            try $0.append(Watched.line("commit: fix"), to: $0.log("a"))
            try await $0.wait()
            try $0.append(Watched.line("commit (amend): Add the snail race"), to: $0.log("a"))
        } == ["fix", "Add the snail race"])
    }

    @Test func twoProjectsAtOnce() async throws {
        let old = Watched.line("commit: old", ago: 100)
        #expect(try await messages(["a": old, "b": old]) {
            try $0.append(Watched.line("commit: in a"), to: $0.log("a"))
            try $0.append(Watched.line("commit: in b") + Watched.line("checkout: moving"), to: $0.log("b"))
        } == ["in a", "in b"])
    }

    @Test func tenCommitsInASecond() async throws {
        let messages = try await messages {
            for number in 1...10 {
                try $0.append(Watched.line("commit: fix \(number)"), to: $0.log("a"))
                try await $0.wait(0.1)
            }
            // The first one is noticed within a second.
            #expect($0.messages.first == "fix 1")
        }
        #expect(messages == (1...10).map { "fix \($0)" })
    }

    @Test func newProject() async throws {
        #expect(try await messages { try $0.append(Watched.line("commit (initial): first"), to: $0.log("new")) } == ["first"])
    }

    /// As Finder does it (all at once), as cp does it (a new file), and then a real commit in the copy.
    @Test(arguments: [true, false])
    func copiedProject(allAtOnce: Bool) async throws {
        let elsewhere = try Watched()
        try elsewhere.append(Watched.line("commit (initial): old", ago: 60) + Watched.line("commit: old", ago: 30), to: elsewhere.log("b"))
        let messages = try await messages {
            if allAtOnce {
                try FileManager.default.copyItem(at: elsewhere.folder.appending(path: "b"), to: $0.folder.appending(path: "b"))
            } else {
                try $0.append(String(contentsOf: elsewhere.log("b"), encoding: .utf8), to: $0.log("b"))
            }
            try await $0.wait()
            #expect($0.messages == [])
            try $0.append(Watched.line("commit: after the copy"), to: $0.log("b"))
        }
        #expect(messages == ["after the copy"])
        try await elsewhere.stop()
    }

    @Test func replacedByALongerCopy() async throws {
        let old = Watched.line("commit: one", ago: 90)
        #expect(try await messages(["a": old]) {
            try Data((old + Watched.line("commit: two", ago: 60)).utf8).write(to: $0.log("a"), options: .atomic)
        } == [])
    }

    @Test func halfALine() async throws {
        let line = Watched.line("commit: complete")
        let messages = try await messages {
            try $0.append(String(line.prefix(60)), to: $0.log("a"))
            try await $0.wait()
            #expect($0.messages == [])
            try $0.append(String(line.dropFirst(60)), to: $0.log("a"))
        }
        #expect(messages == ["complete"])
    }

    /// Git removes old lines and writes the rest to a new file, or the same file gets shorter.
    @Test(arguments: [true, false])
    func shorter(newFile: Bool) async throws {
        let old = (10...20).map { Watched.line("commit: old \($0)", ago: 100) }
        let messages = try await messages(["a": old.joined()]) {
            if newFile {
                try Data(old.suffix(3).joined().utf8).write(to: $0.log("a"), options: .atomic)
            } else {
                truncate($0.log("a").path, off_t(old[0].utf8.count * 3))
            }
            try await $0.wait()
            #expect($0.messages == [])
            try $0.append(Watched.line("commit: after"), to: $0.log("a"))
        }
        #expect(messages == ["after"])
    }

    @Test func goneAndBack() async throws {
        #expect(try await messages {
            try FileManager.default.removeItem(at: $0.folder.appending(path: "a"))
            try await $0.wait(3)
            try $0.append(Watched.line("commit (initial): again"), to: $0.log("a"))
        } == ["again"])
    }

    /// The Mac slept, and the commit is noticed an hour later.
    @Test func afterSleep() async throws {
        let watched = try Watched()
        try watched.append(Watched.line("commit: old", ago: 100), to: watched.log("a"))
        await watched.start()
        try watched.append(Watched.line("commit: before the Mac slept"), to: watched.log("a"))
        try FileManager.default.setAttributes([.modificationDate: Date.now - 3600], ofItemAtPath: watched.log("a").path)
        try await watched.wait()
        try await watched.stop()
        #expect(watched.messages == ["before the Mac slept"])
        #expect(Date.now.timeIntervalSince1970 - watched.commits[0].written >= 3600)
    }

    /// The folder is renamed or deleted, and the reader says so.
    @Test(arguments: [true, false])
    func folderDisappears(isDeleted: Bool) async throws {
        let watched = try Watched()
        try watched.append(Watched.line("commit: old", ago: 100), to: watched.log("a"))
        await watched.start(in: "a")
        let folder = watched.folder.appending(path: "a")
        if isDeleted {
            try FileManager.default.removeItem(at: folder)
        } else {
            try FileManager.default.moveItem(at: folder, to: watched.folder.appending(path: "b"))
        }
        try await watched.wait()
        #expect(watched.moves >= 1)
        #expect(watched.messages == [])
        try await watched.stop()
    }
}

@MainActor
struct ProjectsFolderTests {
    let defaults = UserDefaults(suiteName: "BlameTests")!

    @Test func remembersTheFolder() async throws {
        defer { defaults.removePersistentDomain(forName: "BlameTests") }
        defaults.removePersistentDomain(forName: "BlameTests")
        let projects = ProjectsFolder(defaults: defaults) { _ in }
        projects.open()
        #expect(projects.title == "No projects folder yet")
        #expect(!projects.isWatching)

        let parent = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: parent.appending(path: "Projects"), withIntermediateDirectories: true)
        projects.remember(parent.appending(path: "Projects"))
        projects.open()
        #expect(projects.title == "Projects")
        #expect(projects.isWatching)
        try await Task.sleep(for: .seconds(2))

        // Renamed while the app runs: the name follows.
        try FileManager.default.moveItem(at: parent.appending(path: "Projects"), to: parent.appending(path: "Work"))
        try await Task.sleep(for: .seconds(4))
        #expect(projects.title == "Work")
        #expect(projects.isWatching)

        try FileManager.default.removeItem(at: parent)
        try await Task.sleep(for: .seconds(4))
        #expect(projects.title == "Choose the folder again")
        #expect(!projects.isWatching)

        // The same after the app starts again, and with a bookmark that is broken.
        let restarted = ProjectsFolder(defaults: defaults) { _ in }
        restarted.open()
        #expect(restarted.title == "Choose the folder again")
        defaults.set(Data("broken".utf8), forKey: "folder")
        restarted.open()
        #expect(restarted.title == "Choose the folder again")
    }

    @Test func asksOnlyAtTheFirstStart() {
        let defaults = UserDefaults(suiteName: "BlameTests.start")!
        defer { defaults.removePersistentDomain(forName: "BlameTests.start") }
        defaults.removePersistentDomain(forName: "BlameTests.start")
        #expect(ProjectsFolder(defaults: defaults) { _ in }.asksAtStart())
        // The window was closed without a folder. Nothing comes back, however often the app starts.
        for _ in 1...3 { #expect(!ProjectsFolder(defaults: defaults) { _ in }.asksAtStart()) }

        // Whoever has chosen a folder before is not asked, also if it can't be opened any more.
        defaults.removePersistentDomain(forName: "BlameTests.start")
        defaults.set(Data(), forKey: "folder")
        #expect(!ProjectsFolder(defaults: defaults) { _ in }.asksAtStart())
    }
}
