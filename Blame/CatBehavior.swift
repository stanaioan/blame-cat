/// What the cat does from a moment on, as long as nothing happens. The time comes from outside, in seconds.
nonisolated struct CatBehavior {
    /// When the last commit was written. After 20 minutes without one she sleeps.
    private let lastCommit: Double
    /// With Reduce Motion there are only the two still pictures.
    private let isStill: Bool
    /// The pictures that are left of a short event.
    private var event = 0..<0
    /// The picture of sleep that comes next: 0 and 24, in turns.
    private var breath = 0

    init(lastCommit: Double, isStill: Bool) {
        self.lastCommit = lastCommit
        self.isStill = isStill
    }

    /// The next picture, and how long it stays. Without a time it stays until something happens.
    mutating func next(at now: Double) -> (pose: CatPose, seconds: Double?) {
        let awake = lastCommit + 20 * 60 - now
        if awake <= 0 {
            if isStill { return (.sleep(0), nil) }
            defer { breath = 24 - breath }
            return (.sleep(breath), 2)
        }
        if isStill { return (.idle(0), awake) }
        if let number = event.popFirst() { return (.idle(number), 1 / 12) }
        // A blink comes most often.
        event = [CatPose.blink, CatPose.blink, CatPose.blink, CatPose.look, CatPose.swing].randomElement()!
        return (.idle(0), min(.random(in: 6...14), awake))
    }
}
