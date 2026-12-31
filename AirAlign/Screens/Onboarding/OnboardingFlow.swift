import SwiftUI

/// First run, O1 to O6. Placeholder.
struct OnboardingFlow: View {
    let onFinish: () -> Void

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        Text(verbatim: "OnboardingFlow")
    }
}

#Preview {
    OnboardingFlow(onFinish: {}).appServices(.preview)
}
