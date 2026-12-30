import Foundation

/// What Blame thinks of a commit, from the first line of its message only. When in doubt, it is not lazy.
nonisolated enum Verdict {
    case lazy, small, fat

    private static let lazyWords: Set = [
        "fix", "fixes", "fixed", "bugfix", "hotfix", "wip", "update", "updates", "updated", "change", "changes", "changed",
        "edit", "edits", "test", "tests", "testing", "tmp", "temp", "stuff", "misc", "commit", "save", "final", "finally",
        "oops", "idk", "asdf", "asdfasdf", "asd", "qwe", "qwerty",
    ]
    private static let fillerWords: Set = [
        "a", "an", "the", "some", "more", "again", "another", "small", "minor", "quick", "little", "bug", "bugs", "it",
        "this", "that", "and", "of", "new", "last", "now", "really", "please", "work", "code", "thing", "things",
    ]

    init(message: String) {
        let start = message.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.prefix { $0 != "\n" }
        var line = String(start).trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping

        // The whole message is a version number: "2.0.6", "v0.3", "1.0-beta".
        let version = /[vV]?\p{Nd}+(?:\.\p{Nd}+)+\S*/
        if line.wholeMatch(of: version.matchingSemantics(.unicodeScalar)) != nil {
            self = .small
            return
        }

        // GitHub adds the number of the pull request, not the user.
        line.replace(/\s*\(#\p{Nd}+\)$/.matchingSemantics(.unicodeScalar), with: "")
        // "don't" is one word, also with a curly apostrophe.
        let words = line.lowercased().matches(of: /\p{L}+(?:['’]\p{L}+)?/.matchingSemantics(.unicodeScalar)).map { String($0.output) }

        let hasVersion = line.contains(/(?:^|[^\p{L}\p{N}_.])[vV]?\p{Nd}+\.\p{Nd}/.matchingSemantics(.unicodeScalar))
        let hasDigit = line.contains(/\p{Nd}/.matchingSemantics(.unicodeScalar))
        let isOnlyLazy = words.contains(where: Self.lazyWords.contains) && words.allSatisfy(Self.lazyWords.union(Self.fillerWords).contains)
        let isOneLetter = words.count == 1 && Set(words[0].unicodeScalars).count == 1
        if words.isEmpty || isOnlyLazy && !hasVersion || isOneLetter && !hasDigit {
            self = .lazy
        } else {
            self = words.count >= 4 && line.unicodeScalars.count <= 72 ? .fat : .small
        }
    }
}
