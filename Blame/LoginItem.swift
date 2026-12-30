import Observation
import ServiceManagement

/// The part of SMAppService that "Open at login" needs. The real one is only in BlameApp.swift,
/// so that the tests never register a login item.
protocol LoginItemService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

/// "Open at login". Only macOS knows whether it is on, so nothing is saved here.
@Observable
final class LoginItem {
    private(set) var status = SMAppService.Status.notRegistered
    /// Why the last click did not work. The menu closes with the click, so this stays for the next time it opens.
    private(set) var problem: String?

    @ObservationIgnored private let service: LoginItemService

    init(service: LoginItemService) {
        self.service = service
    }

    var isOn: Bool { status == .enabled }
    /// macOS has the app in its list, but does not open it until the user allows that in System Settings.
    var needsApproval: Bool { status == .requiresApproval }

    func refresh() {
        let old = status
        status = service.status
        if status != old { problem = nil }
    }

    /// What counts is what macOS says afterwards. An error alone can also mean that nothing had to change.
    func turn(on: Bool) {
        var failure: NSError?
        do {
            if on { try service.register() } else { try service.unregister() }
        } catch { failure = error as NSError }
        refresh()
        problem = nil

        guard on ? !isOn && !needsApproval : isOn else { return }
        let reason = failure.map { ": \($0.localizedFailureReason ?? "error \($0.code)")" } ?? ""
        problem = "macOS could not turn this \(on ? "on" : "off")\(reason)"
    }
}
