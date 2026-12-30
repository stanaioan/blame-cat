import AppKit

/// The black square on the top edge of the Dock.
@Observable
final class Square: NSObject {
    /// Why the square is hidden, for the menu.
    private(set) var reason: String?

    private let dock = UserDefaults(suiteName: "com.apple.dock")!
    private let settings = ["persistent-apps", "persistent-others", "recent-apps", "show-recents", "tilesize", "orientation", "autohide"]
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 36, height: 36),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    /// The frame of the display with the Dock, as update() last saw it.
    private var display: NSRect?
    /// The number of the Dock's own window. It changes when the Dock starts again.
    private var dockWindow = kCGNullWindowID
    private var timer: Timer?

    func start() {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.black.cgColor
        panel.contentView = view
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        // On every Space, but not over an app in full screen.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]

        for key in settings { dock.addObserver(self, forKeyPath: key, context: nil) }
        NSWorkspace.shared.addObserver(self, forKeyPath: "runningApplications", context: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(displaysChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        displaysChanged()
    }

    nonisolated override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        Task { @MainActor in update() }
    }

    /// macOS does not say when the Dock moves to another display, so the app looks every 1.5 seconds.
    /// With one display the Dock can't move, and there is no timer.
    @objc private func displaysChanged() {
        timer?.invalidate()
        timer = nil
        if NSScreen.screens.count > 1 {
            timer = .scheduledTimer(timeInterval: 1.5, target: self, selector: #selector(look), userInfo: nil, repeats: true)
        }
        update()
    }

    @objc private func look() {
        if dockScreen()?.frame != display { update() }
    }

    private func update() {
        let values = dock.dictionaryWithValues(forKeys: settings)
        let side = values["orientation"] as? String ?? "bottom"
        reason = side == "bottom" ? nil : "Hidden: the Dock is on the \(side) side"

        let screen = dockScreen()
        display = screen?.frame
        guard reason == nil, values["autohide"] as? Bool != true, let screen else { return panel.orderOut(nil) }

        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        let layout = DockLayout(settings: values, running: running.map { $0.bundleIdentifier ?? "?" }, screenWidth: screen.frame.width)
        panel.setFrameOrigin(NSPoint(x: screen.frame.midX + layout.offset - panel.frame.width / 2, y: screen.frame.minY + layout.height))
        panel.orderFrontRegardless()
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
