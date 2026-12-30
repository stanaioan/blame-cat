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

    private let square: Square
    private let projects: ProjectsFolder

    init() {
        let square = Square()
        let reactions = Reactions(show: square.say)
        self.square = square
        projects = ProjectsFolder { $0.forEach(reactions.add) }

        guard !Self.isTesting else { return }
        // The first turn of the run loop, when the app can have windows.
        DispatchQueue.main.async { [square, projects] in
            square.start()
            projects.open()
        }
    }

    var body: some Scene {
        MenuBarExtra("Blame", isInserted: .constant(!Self.isTesting)) {
            if let reason = square.reason { Text(reason) }
            if let title = projects.title { Text(title) }
            Button("Choose projects folder…") { projects.choose() }
            Button("Quit") { NSApp.terminate(nil) }
        }
    }
}
