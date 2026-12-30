import Foundation

/// Shows the verdicts, one at a time. Messages stay in memory only: never save them, never log them.
final class Reactions {
    private let show: (String?) -> Void
    private var isShowing = false
    private var waiting: Commit?

    /// - Parameter show: gets the text to show, and nil when it is time to hide it.
    init(show: @escaping (String?) -> Void) {
        self.show = show
    }

    /// While a verdict is on the screen new commits wait, and only the last one of them is shown afterwards.
    func add(_ commit: Commit) {
        // An old commit: the Mac was asleep since then. This also counts for one that was waiting.
        guard Date.now.timeIntervalSince1970 - commit.written < 60 else { return }
        guard !isShowing else {
            waiting = commit
            return
        }

        isShowing = true
        show("\(Verdict(message: commit.message)): \(commit.message)")
        Task {
            try? await Task.sleep(for: .seconds(4))
            show(nil)
            isShowing = false
            if let next = waiting {
                waiting = nil
                add(next)
            }
        }
    }
}
