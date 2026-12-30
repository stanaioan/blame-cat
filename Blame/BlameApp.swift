//
//  BlameApp.swift
//  Blame
//
//  Created by Stana ioan on 30/12/2026.
//

import SwiftUI

@main
struct BlameApp: App {
    /// While the tests run, the app shows nothing.
    static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    private let cat: CatWindow
    private let projects: ProjectsFolder

    init() {
        let cat = CatWindow()
        self.cat = cat
        projects = ProjectsFolder(onCommits: cat.notice)

        guard !Self.isTesting else { return }
        // The first turn of the run loop, when the app can have windows.
        DispatchQueue.main.async { [cat, projects] in
            cat.start()
            projects.open()
        }
    }

    var body: some Scene {
        MenuBarExtra("Blame", isInserted: .constant(!Self.isTesting)) {
            if let reason = cat.reason { Text(reason) }
            if let title = projects.title { Text(title) }
            Button("Choose projects folder…") { projects.choose() }
            #if DEBUG
            Button("Sleep now") { cat.lastCommit = 0 }
            Button("Wake up") { cat.lastCommit = Date.now.timeIntervalSince1970 }
            Button("Fat fish") { cat.react(to: .fat) }
            Button("Small fish") { cat.react(to: .small) }
            Button("Bone") { cat.react(to: .lazy) }
            #endif
            Button("Quit") { NSApp.terminate(nil) }
        }
    }
}
