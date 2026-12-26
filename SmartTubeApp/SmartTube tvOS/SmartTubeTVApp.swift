import SmartTubeTV
import SwiftUI

@main
struct SmartTubeTVApp: App {
    @State private var launch = AppLaunch()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UserDefaultsSizeWatch.start()
    }

    var body: some Scene {
        WindowGroup {
            if let services = launch.services {
                RootView()
                    .appServices(services)
                    .onChange(of: services.auth.accessToken, initial: true) { _, _ in
                        services.warmUpSolverIfSignedIn()
                    }
                    .onChange(
                        of: services.settings.settings.phonePageEnabled && scenePhase != .background, initial: true
                    ) { _, serves in
                        services.phonePage.setRunning(serves)
                    }
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            launch.sceneChanged(to: phase)?.enterForeground()
        }
    }
}
