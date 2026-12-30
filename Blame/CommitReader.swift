import CoreServices
import Foundation

/// Notices new commits in a folder with projects. It only reads the logs that git keeps, and never runs git.
actor CommitReader {
    /// How far a log was read, and since when it is known.
    private struct Mark {
        var end: UInt64 = 0
        let since = Date.now.timeIntervalSince1970
    }

    private let folder: URL
    private let onCommits: @MainActor ([Commit]) -> Void
    private let onMove: @MainActor () -> Void
    private let queue = DispatchSerialQueue(label: "com.stana.Blame.commits")
    private var stream: FSEventStreamRef?
    /// By the number of the file, not by its path: a log that was copied here or written again is another file.
    private var marks: [ino_t: Mark] = [:]

    /// FSEvents calls on this queue, so everything here runs on it.
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    /// - Parameters:
    ///   - onCommits: gets the new commits, the last one at the end.
    ///   - onMove: the folder was moved, renamed or deleted.
    init(folder: URL, onCommits: @escaping @MainActor ([Commit]) -> Void, onMove: @escaping @MainActor () -> Void) {
        self.folder = folder
        self.onCommits = onCommits
        self.onMove = onMove
    }

    func start() {
        var context = FSEventStreamContext()
        context.info = Unmanaged.passRetained(self).toOpaque()
        context.release = { Unmanaged<CommitReader>.fromOpaque($0!).release() }
        // Without kFSEventStreamCreateFlagFileEvents there is one event for a folder, not one for each file in it.
        stream = FSEventStreamCreate(nil, { _, info, count, paths, flags, _ in
            let paths = paths.assumingMemoryBound(to: UnsafePointer<CChar>.self)
            let events = (0..<count).map { (path: String(cString: paths[$0]), flags: Int(flags[$0])) }
            Unmanaged<CommitReader>.fromOpaque(info!).takeUnretainedValue().assumeIsolated { $0.changed(events) }
        }, &context, [folder.path] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.3, FSEventStreamCreateFlags(kFSEventStreamCreateFlagWatchRoot))
        guard let stream else { return }
        FSEventStreamSetDispatchQueue(stream, queue)
        FSEventStreamStart(stream)

        // What is in the logs now is old.
        for log in logs() { _ = newCommits(in: log) }
    }

    func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    private func changed(_ events: [(path: String, flags: Int)]) {
        if events.contains(where: { $0.flags & kFSEventStreamEventFlagRootChanged != 0 }) {
            Task { await onMove() }
            return
        }
        // After too many changes at once macOS does not say where they were.
        let isUnclear = events.contains { $0.flags & kFSEventStreamEventFlagMustScanSubDirs != 0 }
        let changed = isUnclear ? logs() : events.filter { Self.hasLog($0.path) }.map { URL(filePath: $0.path).appending(path: "HEAD") }
        let commits = changed.map(newCommits).filter { !$0.isEmpty }.sorted { $0[0].written < $1[0].written }.flatMap(\.self)
        if !commits.isEmpty { Task { await onCommits(commits) } }
    }

    /// Whether this is .git/logs or .git/worktrees/<name>/logs.
    private static func hasLog(_ folder: String) -> Bool {
        guard folder.hasSuffix("/logs/") else { return false }
        let parts = folder.split(separator: "/").dropLast()
        return parts.last == ".git" || parts.dropLast().suffix(2) == [".git", "worktrees"]
    }

    /// The logs of all projects in the folder. It does not look for projects inside a project, so it is quick.
    private func logs() -> [URL] {
        let files = FileManager.default
        var found: [URL] = []
        var folders = [folder]
        while let next = folders.popLast() {
            let git = next.appending(path: ".git")
            if files.fileExists(atPath: git.path) {
                let worktrees = try? files.contentsOfDirectory(at: git.appending(path: "worktrees"), includingPropertiesForKeys: nil)
                found += ([git] + (worktrees ?? [])).map { $0.appending(path: "logs/HEAD") }
            } else {
                let content = try? files.contentsOfDirectory(at: next, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)
                folders += (content ?? []).filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
            }
        }
        return found
    }

    /// Reads the lines that are new in a log, and gives the commits in them.
    private func newCommits(in log: URL) -> [Commit] {
        var info = stat()
        guard let file = try? FileHandle(forReadingFrom: log), fstat(file.fileDescriptor, &info) == 0 else { return [] }

        var mark = marks[info.st_ino] ?? Mark()
        if mark.end > info.st_size { mark = Mark() }
        defer { marks[info.st_ino] = mark }

        try? file.seek(toOffset: mark.end)
        // What comes after the last line break is not complete, and is read next time.
        let newline = UInt8(ascii: "\n")
        guard let new = try? file.readToEnd(), let end = new.lastIndex(of: newline) else { return [] }
        mark.end += UInt64(end + 1)

        let written = Double(info.st_mtimespec.tv_sec) + Double(info.st_mtimespec.tv_nsec) / 1e9
        var commits: [Commit] = []
        for line in new[..<end].split(separator: newline).reversed() {
            guard let commit = Commit(line: String(decoding: line, as: UTF8.self), written: written) else { continue }
            // A project that was copied here brings a new log with old commits.
            guard commit.time > mark.since - 5 else { break }
            commits.insert(commit, at: 0)
        }
        return commits
    }
}

/// A line in a log of git that stands for a commit.
nonisolated struct Commit {
    /// When git started the commit, before the user wrote the message.
    let time: Double
    let message: String
    /// When the log was last written.
    let written: Double

    /// - Returns: nil for a merge, a checkout and everything else that is not a commit.
    init?(line: String, written: Double) {
        let format = /(?s)[0-9a-f]+ [0-9a-f]+ [^>]*> (\d+) [+-]\d+\tcommit(?: \((?:initial|amend)\))?:(?: (.*))?/
        guard let match = line.wholeMatch(of: format.matchingSemantics(.unicodeScalar)), let time = Double(match.1) else { return nil }
        self.time = time
        message = String(match.2 ?? "")
        self.written = written
    }
}
