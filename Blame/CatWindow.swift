import AppKit

/// The window with the cat, on the top edge of the Dock.
@Observable
final class CatWindow: NSObject {
    /// Why the cat is hidden, for the menu.
    private(set) var reason: String?
    /// When the last commit was written, in seconds since 1970.
    var lastCommit = Date.now.timeIntervalSince1970 { didSet { play() } }

    private let dock = UserDefaults(suiteName: "com.apple.dock")!
    private let settings = ["persistent-apps", "persistent-others", "recent-apps", "show-recents", "tilesize", "orientation", "autohide"]
    /// One pixel of the cat is 2 x 2 points.
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 2 * CatPicture.width, height: 2 * CatPicture.height),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    /// The frame of the display with the Dock, as update() last saw it.
    private var display: NSRect?
    /// The number of the Dock's own window. It changes when the Dock starts again.
    private var dockWindow = kCGNullWindowID
    private var timer: Timer?
    private var pictures: Task<Void, Never>?
    /// Finished pictures. She shows the same few again and again, and drawing them costs the most.
    private var images: [CatPose: CGImage] = [:]
    private var isScreenOff = false
    private var isLocked = false
    /// macOS sends these two, but has no constants for them.
    private static let locked = Notification.Name("com.apple.screenIsLocked")
    private static let unlocked = Notification.Name("com.apple.screenIsUnlocked")

    func start() {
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
        // The tail hangs in front of the Dock.
        panel.level = NSWindow.Level(Int(CGWindowLevelForKey(.dockWindow)) + 1)
        // On every Space, but not over an app in full screen.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]

        for key in settings { dock.addObserver(self, forKeyPath: key, context: nil) }
        NSWorkspace.shared.addObserver(self, forKeyPath: "runningApplications", context: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(update), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(play), name: NSWindow.didChangeOcclusionStateNotification, object: panel)
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(play), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            workspace.addObserver(self, selector: #selector(screenChanged), name: name, object: nil)
        }
        for name in [Self.locked, Self.unlocked] {
            // Also while another app is in front.
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(screenChanged), name: name, object: nil, suspensionBehavior: .deliverImmediately)
        }
        update()
    }

    /// A commit wakes her, but not an old one that is noticed after the Mac slept.
    func notice(_ commits: [Commit]) {
        lastCommit = commits.map(\.written).reduce(lastCommit, max)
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
        play()
    }

    /// Shows one picture after the other, but only while she can be seen. In full screen her window is not visible.
    @objc private func play() {
        pictures?.cancel()
        guard panel.occlusionState.contains(.visible), !isScreenOff, !isLocked else { return }
        pictures = Task {
            var cat = CatBehavior(lastCommit: lastCommit, isStill: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
            while !Task.isCancelled {
                let (pose, seconds) = cat.next(at: Date.now.timeIntervalSince1970)
                let image = images[pose] ?? CatPicture(pose).image
                images[pose] = image
                panel.contentView?.layer?.contents = image
                guard let seconds else { return }
                try? await Task.sleep(for: .seconds(seconds))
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

        guard reason == nil else { return panel.orderOut(nil) }

        // macOS does not say when the Dock moves to another display, so the app looks every 1.5 seconds.
        // With one display the Dock can't move, and there is no timer.
        if NSScreen.screens.count > 1 {
            timer = .scheduledTimer(timeInterval: 1.5, target: self, selector: #selector(look), userInfo: nil, repeats: true)
        }
        let screen = dockScreen()
        display = screen?.frame
        guard let screen else { return panel.orderOut(nil) }

        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        let layout = DockLayout(settings: values, running: running.map { $0.bundleIdentifier ?? "?" }, screenWidth: screen.frame.width)
        panel.setFrameOrigin(Self.origin(layout, on: screen.frame))
        panel.orderFrontRegardless()
    }

    /// Where the window has its lower left corner, always on whole points.
    nonisolated static func origin(_ layout: DockLayout, on screen: NSRect) -> NSPoint {
        NSPoint(x: (screen.midX + layout.offset).rounded() - Double(2 * CatPicture.middleColumn),
                y: (screen.minY + layout.height).rounded() - Double(2 * (CatPicture.height - CatPicture.dockRow)))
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
