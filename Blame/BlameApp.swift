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

    private let square = Square()

    init() {
        guard !Self.isTesting else { return }
        // The first turn of the run loop, when the app can have windows.
        DispatchQueue.main.async { [square] in square.start() }
    }

    var body: some Scene {
        MenuBarExtra("Blame", isInserted: .constant(!Self.isTesting)) {
            if let reason = square.reason { Text(reason) }
            Button("Quit") { NSApp.terminate(nil) }
        }
    }
}
