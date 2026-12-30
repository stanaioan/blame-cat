//
//  BlameApp.swift
//  Blame
//
//  Created by Stana ioan on 30/12/2026.
//

import ServiceManagement
import SwiftUI

/// The real login item. The tests use their own.
extension SMAppService: LoginItemService {}

@main
struct BlameApp: App {
    /// While the tests run, the app shows nothing.
    static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    private let cat: CatWindow
    private let projects: ProjectsFolder
    private let login = LoginItem(service: SMAppService.mainApp)

    init() {
        let cat = CatWindow()
        self.cat = cat
        projects = ProjectsFolder(onCommits: cat.notice)

        guard !Self.isTesting else { return }
        // Each time the panel opens: this can change in System Settings at any time.
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: nil) { [login] _ in
            MainActor.assumeIsolated { login.refresh() }
        }
        // The first turn of the run loop, when the app can have windows.
        DispatchQueue.main.async { [cat, projects] in
            cat.start()
            projects.open()
            // A little later. Opening the window takes so long that the cat would only appear together with it.
            Task {
                try? await Task.sleep(for: .seconds(1))
                if projects.asksAtStart() { projects.choose() }
            }
        }
    }

    var body: some Scene {
        MenuBarExtra(isInserted: .constant(!Self.isTesting)) {
            Panel(cat: cat, projects: projects, login: login)
        } label: {
            Image(nsImage: cat.isAsleep ? Self.closedEyes : Self.openEyes)
                .accessibilityLabel("Blame")
        }
        .menuBarExtraStyle(.window)
    }

    private static let openEyes = eyes(isAsleep: false), closedEyes = eyes(isAsleep: true)

    /// Sharp on every display: one picture for normal ones, and one for Retina.
    static func eyes(isAsleep: Bool) -> NSImage {
        let rows = CatPicture.menuBar(isAsleep: isAsleep)
        let image = NSImage(size: NSSize(width: rows[0].count, height: rows.count))
        for scale in [1, 2] {
            let picture = NSBitmapImageRep(cgImage: CatPicture.image(CatPicture.enlarged(rows, by: scale)))
            picture.size = image.size
            image.addRepresentation(picture)
        }
        return image
    }
}
