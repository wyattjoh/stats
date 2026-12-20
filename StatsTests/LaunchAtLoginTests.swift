import ServiceManagement
import Testing

@testable import Stats

@Suite("Launch at Login state")
struct LaunchAtLoginTests {
    @Test("only an enabled login item shows the toggle on")
    func toggleReflectsStatus() {
        #expect(LaunchAtLogin.isOn(for: .enabled))
        #expect(!LaunchAtLogin.isOn(for: .notRegistered))
        #expect(!LaunchAtLogin.isOn(for: .notFound))
    }

    @Test("a login item awaiting approval in System Settings shows the toggle off")
    func requiresApprovalIsOff() {
        #expect(!LaunchAtLogin.isOn(for: .requiresApproval))
    }
}
