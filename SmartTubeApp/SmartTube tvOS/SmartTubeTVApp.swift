import SmartTubeTV
import SwiftUI

@main
struct SmartTubeTVApp: App {
    @State private var launch = AppLaunch()
    @State private var pendingURL: URL?
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UserDefaultsSizeWatch.start()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let services = launch.services {
                    RootView(pendingURL: $pendingURL)
                        .appServices(services)
                        .onChange(of: services.auth.accessToken, initial: true) { _, _ in
                            services.warmUpSolverIfSignedIn()
                        }
                        .onChange(
                            of: services.settings.settings.phonePageEnabled && scenePhase != .background, initial: true
                        ) { _, serves in
                            services.phonePage.setRunning(serves)
                        }
                } else {
                    ProgressView()
                }
            }
            // A Top Shelf link can arrive before the first active scene.
            .onOpenURL { pendingURL = $0 }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            launch.sceneChanged(to: phase)?.enterForeground()
        }
    }
}
