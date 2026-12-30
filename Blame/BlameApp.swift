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
        // Each time the menu opens, just before it is on the screen: this can change in System Settings at any time.
        NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { [login] _ in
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
        MenuBarExtra("Blame", isInserted: .constant(!Self.isTesting)) {
            if let reason = cat.reason { Text(reason) }
            Text(projects.title)
            Button("Choose projects folder…") { projects.choose() }
            #if DEBUG
            Button("Sleep now") { cat.lastCommit = 0 }
            Button("Wake up") { cat.lastCommit = Date.now.timeIntervalSince1970 }
            Button("Fat fish") { cat.react(to: .fat) }
            Button("Small fish") { cat.react(to: .small) }
            Button("Bone") { cat.react(to: .lazy) }
            Button("First start") { projects.showFirstStart() }
            #endif
            Toggle("Open at login", isOn: Binding { login.isOn } set: { login.turn(on: $0) })
            if login.needsApproval {
                Button("Allow in System Settings…") { SMAppService.openSystemSettingsLoginItems() }
            }
            if let problem = login.problem { Text(problem) }
            Button("Quit") { NSApp.terminate(nil) }
        }
    }
}
