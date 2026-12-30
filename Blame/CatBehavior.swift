/// What the cat does, one picture after the other. The time comes from outside, in seconds since 1970.
nonisolated struct CatBehavior {
    /// When the last commit was written.
    var lastCommit: Double
    /// With Reduce Motion there are only still pictures.
    var isStill: Bool
    /// The commit she reacts to now.
    private var current: (verdict: Verdict, written: Double)?
    /// The newest commit that still waits for a reaction.
    private var waiting: (verdict: Verdict, written: Double)?
    /// The pictures that are left of a reaction or of a short event.
    private var left: ArraySlice<CatPose> = []
    /// The picture of sleep that comes next: 0 and 24, in turns.
    private var breath = 0
    private var isAsleep = false

    var isReacting: Bool { current != nil }
    /// After 20 minutes without a commit she sleeps.
    private var bedtime: Double { lastCommit + 20 * 60 }

    init(lastCommit: Double, isStill: Bool) {
        self.lastCommit = lastCommit
        self.isStill = isStill
    }

    /// The newest commit waits for a reaction, and an older one that still waited is forgotten.
    /// - Returns: whether she can react now. A reaction always plays to the end.
    mutating func notice(_ verdict: Verdict, written: Double) -> Bool {
        // She also falls asleep while she can't be seen.
        if written >= bedtime { isAsleep = true }
        // Not always the newest: after the Mac slept, an old commit can be noticed.
        lastCommit = max(lastCommit, written)
        waiting = (verdict, written)
        return !isReacting
    }

    /// She can't be seen any more, or has to start again. A reaction that is cut off waits, but not if there is a newer commit.
    mutating func stop() {
        // In the last pictures of a reaction she only sits again. Then it was seen, and is not played once more.
        let wasSeen = !isStill && left.count <= 8
        if !wasSeen { waiting = waiting ?? current }
        current = nil
        left = []
    }

    /// The next picture, and how long it stays. Without a time it stays until something happens.
    mutating func next(at now: Double) -> (pose: CatPose, seconds: Double?) {
        let closedEyes = CatPose.idle(CatPose.blink.lowerBound)
        if isReacting, let pose = left.popFirst() {
            if pose != closedEyes { isAsleep = false }
            return (pose, 1 / 12)
        }

        // While she can't be seen, a commit waits at most 10 minutes.
        current = waiting.flatMap { now - $0.written <= 10 * 60 ? $0 : nil }
        waiting = nil
        if let verdict = current?.verdict {
            let (count, still) = CatPose.reaction(to: verdict)
            if isStill { return (.reaction(verdict, still), 3) }
            // If she sleeps, she wakes up first: half a second with closed eyes.
            left = ArraySlice(repeating: closedEyes, count: isAsleep ? 6 : 0) + (0..<count).map { .reaction(verdict, $0) }
            return next(at: now)
        }

        isAsleep = now >= bedtime
        if isAsleep {
            if isStill { return (.sleep(0), nil) }
            defer { breath = 24 - breath }
            return (.sleep(breath), 2)
        }
        if isStill { return (.idle(0), bedtime - now) }
        if let pose = left.popFirst() { return (pose, 1 / 12) }
        // A blink comes most often.
        let event = [CatPose.blink, CatPose.blink, CatPose.blink, CatPose.look, CatPose.swing].randomElement()!
        left = event.map(CatPose.idle)[...]
        return (.idle(0), min(.random(in: 6...14), bedtime - now))
    }
}
