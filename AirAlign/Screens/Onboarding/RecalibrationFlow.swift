import SwiftUI

/// O3 to O5, presented modally. Calls `onFinish` when saved or cancelled.
/// `AppServices.isCalibrating` is `true` while it is on screen; on saving, the
/// calibration and the line are stored before it turns `false`.
struct RecalibrationFlow: View {
    let onFinish: () -> Void

    @Environment(AppServices.self) private var services

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        OnboardingContainer(services: services, kind: .recalibration) {
            services.isCalibrating = false
            onFinish()
        }
        .onAppear { services.isCalibrating = true }
        .onDisappear { services.isCalibrating = false }
    }
}

#Preview {
    RecalibrationFlow(onFinish: {}).appServices(.preview)
}
