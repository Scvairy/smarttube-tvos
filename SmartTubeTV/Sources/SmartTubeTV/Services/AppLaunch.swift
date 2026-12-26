import SwiftUI

/// One set of services for the life of the application, including subsequent wakes.
@MainActor @Observable
public final class AppLaunch {
    public private(set) var services: AppServices?

    public init() {
        services = AppServices()
    }

    /// Returns the services that need a foreground refresh.
    public func sceneChanged(to phase: ScenePhase) -> AppServices? {
        guard phase == .active else { return nil }
        return services
    }
}

extension AppServices {
    /// The refresh timer doesn't run while the Apple TV sleeps.
    public func enterForeground() {
        Task {
            await auth.refreshIfNeeded()
            auth.handleForeground()
        }
        warmUpSolverIfSignedIn()
        prepareForPlayback()
    }

    /// Re-run on wake to pick up a newer player script.
    public func warmUpSolverIfSignedIn() {
        guard auth.accessToken != nil else { return }
        NChallengeSolverWarmUp.start()
    }
}
