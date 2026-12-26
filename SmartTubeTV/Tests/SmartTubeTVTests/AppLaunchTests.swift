import Testing

@testable import SmartTubeTV

@MainActor
struct AppLaunchTests {
    @Test("A background launch must not read an account or construct the signed-in client")
    func backgroundLaunch() {
        let launch = AppLaunch()
        #expect(launch.services == nil)
        #expect(launch.sceneChanged(to: .background) == nil)
        #expect(launch.sceneChanged(to: .inactive) == nil)
        #expect(launch.services == nil)
    }

    @Test("The first active scene creates services once and a wake refreshes the same account")
    func firstActivationAndWake() throws {
        let launch = AppLaunch()
        let first = try #require(launch.sceneChanged(to: .active))
        #expect(launch.services === first)
        #expect(launch.sceneChanged(to: .inactive) == nil)
        #expect(launch.sceneChanged(to: .background) == nil)
        #expect(launch.sceneChanged(to: .active) === first)
    }
}
