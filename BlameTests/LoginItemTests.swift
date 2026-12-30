import Foundation
import ServiceManagement
import Testing
@testable import Blame

/// Plays macOS. No real login item is ever read, registered or removed.
@MainActor final class FakeLoginItemService: LoginItemService {
    var status: SMAppService.Status
    /// The status that a call leaves behind, and what it throws. Nil leaves the status as it was.
    var next: SMAppService.Status?
    var error: Error?
    private(set) var calls: [String] = []

    init(_ status: SMAppService.Status, next: SMAppService.Status? = nil, error: Error? = nil) {
        (self.status, self.next, self.error) = (status, next, error)
    }

    func register() throws { try answer("register") }
    func unregister() throws { try answer("unregister") }

    private func answer(_ call: String) throws {
        calls.append(call)
        if let next { status = next }
        if let error { throw error }
    }
}

@MainActor struct LoginItemTests {
    /// How macOS says no, with and without words.
    nonisolated static func failure(_ code: Int, _ reason: String? = nil) -> NSError {
        NSError(domain: "made up", code: code, userInfo: reason.map { [NSLocalizedFailureReasonErrorKey: $0] } ?? [:])
    }

    @Test(arguments: [.notFound, .notRegistered, .requiresApproval, .enabled] as [SMAppService.Status])
    func lookingNeverChangesAnything(status: SMAppService.Status) {
        let service = FakeLoginItemService(status)
        let login = LoginItem(service: service)
        login.refresh()
        #expect(service.calls.isEmpty)
        #expect(login.isOn == (status == .enabled) && login.needsApproval == (status == .requiresApproval) && login.problem == nil)
    }

    @Test func onAndOff() {
        let service = FakeLoginItemService(.notFound, next: .enabled)
        let login = LoginItem(service: service)
        login.turn(on: true)
        #expect(login.isOn && login.problem == nil)
        service.next = .notRegistered
        login.turn(on: false)
        #expect(!login.isOn && login.problem == nil)
        #expect(service.calls == ["register", "unregister"])
    }

    @Test func changesInSystemSettingsAreSeen() {
        let service = FakeLoginItemService(.enabled)
        let login = LoginItem(service: service)
        for status in [.enabled, .requiresApproval, .enabled, .notRegistered] as [SMAppService.Status] {
            service.status = status
            login.refresh()
            #expect(login.isOn == (status == .enabled) && login.needsApproval == (status == .requiresApproval))
        }
    }

    @Test(arguments: [nil, failure(kSMErrorLaunchDeniedByUser)])
    func approvalIsNotAFailure(error: NSError?) {
        let login = LoginItem(service: FakeLoginItemService(.notRegistered, next: .requiresApproval, error: error))
        login.turn(on: true)
        #expect(!login.isOn && login.needsApproval && login.problem == nil)
    }

    @Test func theReasonIsStillThereWhenThePanelOpensAgain() {
        let service = FakeLoginItemService(.notRegistered, error: Self.failure(1, "Operation not permitted"))
        let login = LoginItem(service: service)
        login.turn(on: true)
        login.refresh()
        #expect(!login.isOn && login.problem == "macOS could not turn this on: Operation not permitted")

        // The next try works.
        (service.next, service.error) = (.enabled, nil)
        login.turn(on: true)
        #expect(login.isOn && login.problem == nil)

        // macOS gives no words, only a number.
        (service.next, service.error) = (nil, Self.failure(kSMErrorInvalidSignature))
        login.turn(on: false)
        login.refresh()
        #expect(login.isOn && login.problem == "macOS could not turn this off: error 3")

        // Turned off in System Settings instead.
        service.status = .notRegistered
        login.refresh()
        #expect(!login.isOn && login.problem == nil)
    }

    /// macOS says yes, but the status says no.
    @Test func successWithoutEffectIsAFailure() {
        let login = LoginItem(service: FakeLoginItemService(.notFound))
        login.turn(on: true)
        #expect(!login.isOn && login.problem == "macOS could not turn this on")
    }

    @Test func alreadyDoneIsNotAFailure() {
        let on = LoginItem(service: FakeLoginItemService(.notRegistered, next: .enabled, error: Self.failure(kSMErrorAlreadyRegistered)))
        on.turn(on: true)
        #expect(on.isOn && on.problem == nil)
        let off = LoginItem(service: FakeLoginItemService(.enabled, next: .notRegistered, error: Self.failure(kSMErrorJobNotFound)))
        off.turn(on: false)
        #expect(!off.isOn && off.problem == nil)
    }
}
