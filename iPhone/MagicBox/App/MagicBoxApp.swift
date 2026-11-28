import SwiftUI

@main
struct MagicBoxApp: App {
    @State private var appAttestService: AppAttestService
    @State private var sessionService: SessionService
    @State private var motionService = GameHubMotionService()

    init() {
        let appAttestService = AppAttestService()
        _appAttestService = State(initialValue: appAttestService)
        _sessionService = State(initialValue: SessionService(appAttestRecovery: appAttestService))
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(appAttestService)
                .environment(sessionService)
                .environment(motionService)
                .task {
                    motionService.startMonitoring()
                    await appAttestService.ensureRegistered()
                    if appAttestService.isRegistered {
                        await sessionService.ensureAuthenticated()
                    }
                }
        }
    }
}
