// Onboarding on the first run, the home screen afterwards.

import SwiftUI

struct RootView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .onChange(of: scenePhase, initial: true) { _, phase in
                Task { await services.session.sceneChanged(to: phase) }
            }
    }

    @ViewBuilder private var content: some View {
        if services.settings.hasCompletedOnboarding {
            NowScreen()
        } else {
            OnboardingFlow(onFinish: finishOnboarding)
        }
    }

    private func finishOnboarding() {
        services.updateSettings { $0.hasCompletedOnboarding = true }
        Task { await services.session.start() }
    }
}

#Preview {
    RootView().appServices(.preview)
}
