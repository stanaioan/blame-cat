import AppKit

/// The cat on the top edge of the Dock. She is made of two windows that meet at this edge.
@Observable
final class CatWindow: NSObject {
    /// Why the cat is hidden, for the panel.
    private(set) var reason: String?
    /// What she does, and which commit still waits.
    private(set) var behavior = CatBehavior(lastCommit: Date.now.timeIntervalSince1970, isStill: false)
    /// When the last commit was written, in seconds since 1970.
    var lastCommit: Double {
        get { behavior.lastCommit }
        set {
            behavior.lastCommit = newValue
            setAlarm()
            if !behavior.isReacting { play() }
        }
    }
    /// The last commit and what she thinks of it, for the panel. Only in memory: it is never saved.
    private(set) var judged: (message: String, verdict: Verdict, written: Double)?
    /// Whether her eyes are closed in the menu bar and in the panel. Also right while she can't be seen on the Dock.
    private(set) var isAsleep = false
    private var alarm: Task<Void, Never>?

    private let dock = UserDefaults(suiteName: "com.apple.dock")!
    private let settings = ["persistent-apps", "persistent-others", "recent-apps", "show-recents", "tilesize", "orientation", "autohide"]
    /// What is above the edge. It is behind the Dock's own window, so that the name of an icon appears in front of her.
    let body = CatWindow.panel(level: .floating)
    /// What is below the edge. The tail hangs in front of the Dock, and the bone falls in front of it.
    let tail = CatWindow.panel(level: NSWindow.Level(Int(CGWindowLevelForKey(.dockWindow)) + 1))
    private var panels: [NSPanel] { [body, tail] }
    /// The frame of the display with the Dock, as update() last saw it.
    private var display: NSRect?
    /// The number of the Dock's own window. It changes when the Dock starts again.
    private var dockWindow = kCGNullWindowID
    private var timer: Timer?
    /// Shows her pictures. Nothing while she can't be seen.
    private var pictures: Task<Void, Never>?
    /// Finished pictures. She shows the same few again and again, and drawing them costs the most.
    private var images: [CatPose: CGImage] = [:]
    private var isScreenOff = false
    private var isLocked = false
    /// macOS sends these two, but has no constants for them.
    private static let locked = Notification.Name("com.apple.screenIsLocked")
    private static let unlocked = Notification.Name("com.apple.screenIsUnlocked")

    private static func panel(level: NSWindow.Level) -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let view = panel.contentView
        view?.wantsLayer = true
        // The pictures go straight into the layer, and nothing smooths them.
        view?.layerContentsRedrawPolicy = .never
        view?.layer?.magnificationFilter = .nearest
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        // VoiceOver ignores her.
        panel.setAccessibilityElement(false)
        panel.level = level
        // On every Space, but not over an app in full screen.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        return panel
    }

    func start() {
        for key in settings { dock.addObserver(self, forKeyPath: key, context: nil) }
        NSWorkspace.shared.addObserver(self, forKeyPath: "runningApplications", context: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(update), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        for panel in panels {
            NotificationCenter.default.addObserver(self, selector: #selector(visibilityChanged), name: NSWindow.didChangeOcclusionStateNotification, object: panel)
        }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(play), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            workspace.addObserver(self, selector: #selector(screenChanged), name: name, object: nil)
        }
        for name in [Self.locked, Self.unlocked] {
            // Also while another app is in front.
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(screenChanged), name: name, object: nil, suspensionBehavior: .deliverImmediately)
        }
        setAlarm()
        update()
    }

    /// She reacts to the newest commit.
    func notice(_ commits: [Commit]) {
        guard let newest = commits.last else { return }
        let verdict = Verdict(message: newest.message)
        // After the Mac slept, an old commit can be noticed after a newer one.
        if newest.written >= judged?.written ?? 0 { judged = (newest.message, verdict, newest.written) }
        react(to: verdict, written: newest.written)
    }

    func react(to verdict: Verdict, written: Double = Date.now.timeIntervalSince1970) {
        let canReact = behavior.notice(verdict, written: written)
        setAlarm()
        if canReact { play() }
    }

    /// Opens her eyes, and closes them when it is time to sleep.
    private func setAlarm() {
        alarm?.cancel()
        let left = behavior.bedtime - Date.now.timeIntervalSince1970
        isAsleep = left <= 0
        guard left > 0 else { return }
        alarm = Task {
            // Its clock also goes on while the Mac sleeps.
            guard (try? await Task.sleep(for: .seconds(left))) != nil else { return }
            isAsleep = true
        }
    }

    nonisolated override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        Task { @MainActor in update() }
    }

    /// The screen goes off or on, or the Mac is locked or unlocked.
    @objc private func screenChanged(_ notification: Notification) {
        switch notification.name {
        case NSWorkspace.screensDidSleepNotification: isScreenOff = true
        case NSWorkspace.screensDidWakeNotification: isScreenOff = false
        case Self.locked: isLocked = true
        default: isLocked = false
        }
        update()
        visibilityChanged()
    }

    /// In full screen her windows are not visible.
    private var canBeSeen: Bool {
        panels.contains { $0.occlusionState.contains(.visible) } && !isScreenOff && !isLocked
    }

    @objc private func visibilityChanged() {
        if canBeSeen != (pictures != nil) { play() }
    }

    /// Starts again, and shows one picture after the other, but only while she can be seen.
    @objc private func play() {
        pictures?.cancel()
        pictures = nil
        behavior.stop()
        guard canBeSeen else { return }
        behavior.isStill = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        pictures = Task {
            while !Task.isCancelled {
                let (pose, seconds) = behavior.next(at: Date.now.timeIntervalSince1970)
                let image = images[pose] ?? CatPicture(pose).image
                // Not those of a reaction: they are many, and she needs each only once.
                if !behavior.isReacting { images[pose] = image }
                // At once, so that both windows change at the same moment.
                for panel in panels { panel.contentView?.layer?.contents = image }
                guard let seconds else { return }
                // Exactly this long. Otherwise macOS makes 3.2 seconds out of 3.
                try? await Task.sleep(for: .seconds(seconds), tolerance: .zero)
            }
        }
    }

    @objc private func look() {
        if dockScreen()?.frame != display { update() }
    }

    /// Puts her above the icon, or hides her.
    @objc private func update() {
        timer?.invalidate()
        timer = nil
        guard !isScreenOff, !isLocked else { return }

        let values = dock.dictionaryWithValues(forKeys: settings)
        let side = values["orientation"] as? String ?? "bottom"
        reason = if side != "bottom" {
            "Hidden: the Dock is on the \(side) side"
        } else if values["autohide"] as? Bool == true {
            "Hidden: the Dock hides by itself"
        } else {
            nil
        }

        guard reason == nil else { return panels.forEach { $0.orderOut(nil) } }

        // macOS does not say when the Dock moves to another display, so the app looks every 1.5 seconds.
        // With one display the Dock can't move, and there is no timer.
        if NSScreen.screens.count > 1 {
            timer = .scheduledTimer(timeInterval: 1.5, target: self, selector: #selector(look), userInfo: nil, repeats: true)
        }
        let screen = dockScreen()
        display = screen?.frame
        guard let screen else { return panels.forEach { $0.orderOut(nil) } }

        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        let layout = DockLayout(settings: values, running: running.map { $0.bundleIdentifier ?? "?" }, screenWidth: screen.frame.width)
        place(at: Self.corner(layout, on: screen.frame), bottom: screen.frame.minY)
        panels.forEach { $0.orderFrontRegardless() }
    }

    /// Both windows meet at the corner. The lower one ends at the bottom of the screen: the bone falls out there, also if another display is below.
    func place(at corner: NSPoint, bottom: Double) {
        let height = Double(CatPicture.height), edge = Double(CatPicture.dockRow)
        for (panel, first, count) in [(body, 0, edge), (tail, edge, (corner.y - bottom) / 2)] {
            // One pixel of the cat is 2 x 2 points.
            panel.setFrame(NSRect(x: corner.x, y: corner.y + 2 * (edge - first - count), width: Double(2 * CatPicture.width), height: 2 * count), display: false)
            // A layer counts from the bottom, and in parts of the whole picture.
            panel.contentView?.layer?.contentsRect = CGRect(x: 0, y: (height - first - count) / height, width: 1, height: count / height)
        }
    }

    /// Where the two windows meet on the left, at the top edge of the Dock and always on whole points.
    nonisolated static func corner(_ layout: DockLayout, on screen: NSRect) -> NSPoint {
        NSPoint(x: (screen.midX + layout.offset).rounded() - Double(2 * CatPicture.middleColumn), y: (screen.minY + layout.height).rounded())
    }

    /// The display with the Dock: the Dock's own window is as large as that display.
    /// visibleFrame is no help, macOS does not update it when the Dock moves to another display.
    private func dockScreen() -> NSScreen? {
        let screens = NSScreen.screens
        guard screens.count > 1 else { return screens.first }

        func dock(in windows: CFArray?) -> NSDictionary? {
            (windows as? [NSDictionary])?.first {
                $0[kCGWindowOwnerName] as? String == "Dock" && $0[kCGWindowLayer] as? Int == Int(CGWindowLevelForKey(.dockWindow))
            }
        }
        // The list of all windows costs much more than one window, so it is only read to find the number.
        var number = UnsafeRawPointer(bitPattern: UInt(dockWindow))
        let window = dock(in: CGWindowListCreateDescriptionFromArray(CFArrayCreate(nil, &number, 1, nil)))
            ?? dock(in: CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID))
        dockWindow = window?[kCGWindowNumber] as? CGWindowID ?? kCGNullWindowID

        guard let bounds = window?[kCGWindowBounds] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
        // The window list counts down from the top of the first display, AppKit counts up from its bottom.
        let middle = NSPoint(x: frame.midX, y: screens[0].frame.maxY - frame.midY)
        return screens.first { $0.frame.contains(middle) }
    }
}
