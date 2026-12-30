import Testing
@testable import Blame

struct VerdictTests {
    @Test(arguments: [
        ("fix", .lazy),
        ("Fix", .lazy),
        ("fixes", .lazy),
        ("fix.", .lazy),
        ("fix!!", .lazy),
        ("2 fixes", .lazy),
        ("fix bug", .lazy),
        ("fix again", .lazy),
        ("more fixes", .lazy),
        ("minor changes", .lazy),
        ("wip", .lazy),
        ("WIP 3", .lazy),
        ("update", .lazy),
        ("asdf", .lazy),
        (".", .lazy),
        ("...", .lazy),
        ("", .lazy),
        ("123", .lazy),
        ("x", .lazy),
        ("aaaa", .lazy),
        ("final", .lazy),
        ("final 2", .lazy),
        ("final final", .lazy),
        ("test", .lazy),
        ("👍", .lazy),
        ("fix:", .lazy),
        ("some more stuff", .lazy),
        ("fix login", .small),
        ("fix: crash on launch", .fat),
        ("Fix crash", .small),
        ("update README", .small),
        ("scenes", .small),
        ("install", .small),
        ("Initial commit", .small),
        ("remame", .small),
        ("v0.3", .small),
        ("2.0.6", .small),
        ("0.94", .small),
        ("1.0-beta", .small),
        ("v1", .small),
        ("2026", .lazy),
        ("fixes (#5266)", .lazy),
        ("release v0.3", .small),
        ("update 2.0.6", .small),
        ("Update to 2.0.6", .small),
        ("fix v0.3", .small),
        ("update 2", .lazy),
        ("weekly bar fix", .small),
        ("test the parser", .small),
        ("Add the snail race", .fat),
        ("Explain why there are no numbers", .fat),
        ("Add open at login", .fat),
        ("Don't wake the cat up", .fat),
        ("Don’t wake her", .small),
        ("Repară cititorul de commit-uri", .fat),
        ("Rewrite the way the menu bar finds its own icons after a restart (#12345)", .fat),
        ("Fix disappearing reset scene, lost status line and missing script", .fat),
        ("This is a very long first line that says everything about the change and still does not stop anywhere", .small),
    ] as [(String, Verdict)])
    func example(message: String, verdict: Verdict) {
        #expect(Verdict(message: message) == verdict)
    }

    @Test(arguments: [
        ("fix\n\nThe snail started before the others", .lazy), ("fix\r\nThe snail started first", .lazy), ("Add the snail race\n\nfix", .fat),
        ("cleanup", .small), ("tweak", .small), ("fix for it", .small), ("x (#12)", .lazy), ("x1", .small), ("rock'n'roll", .small),
        // 72 characters and 73, and a number from GitHub that is not counted.
        ("Add the snail " + String(repeating: "a", count: 58), .fat), ("Add the snail " + String(repeating: "a", count: 59), .small),
        ("Add the snail " + String(repeating: "a", count: 58) + " (#12345)", .fat),
    ] as [(String, Verdict)])
    func more(message: String, verdict: Verdict) {
        #expect(Verdict(message: message) == verdict)
    }
}
