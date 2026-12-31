import SwiftUI

/// First run, O1 to O6. It saves the calibration, marks onboarding as done and
/// asks for notifications before calling `onFinish`. It does not start a session.
struct OnboardingFlow: View {
    let onFinish: () -> Void

    @Environment(AppServices.self) private var services

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        OnboardingContainer(services: services, kind: .firstRun, onFinish: onFinish)
    }
}

#Preview {
    OnboardingFlow(onFinish: {}).appServices(.preview(.permissionNeeded))
}
