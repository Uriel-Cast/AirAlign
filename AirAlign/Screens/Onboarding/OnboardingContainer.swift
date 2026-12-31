// Hosts the steps of both flows over one model: it follows the sensor, ticks and
// closes. The first run and the recalibration share it.

import SwiftUI

struct OnboardingContainer: View {
    private let onFinish: () -> Void

    @State private var model: OnboardingModel
    @Environment(AppServices.self) private var services
    @Environment(\.scenePhase) private var scenePhase

    init(services: AppServices, kind: OnboardingFlowKind, onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
        _model = State(initialValue: OnboardingModel(services: services, kind: kind))
    }

    var body: some View {
        // A container with a stable identity: the tasks must not restart per step.
        ZStack {
            step
        }
        .task { await model.run() }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                model.tick()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await model.refreshPermission() }
            }
        }
        .onChange(of: model.step) {
            AccessibilityNotification.ScreenChanged().post()
        }
        .onDisappear { model.shutdown() }
    }

    @ViewBuilder private var step: some View {
        switch model.step {
        case .welcome:
            OnboardingWelcomeStep(model: model)
        case .connect:
            OnboardingConnectStep(model: model)
        case .neutral:
            OnboardingNeutralStep(model: model, close: close)
        case .slump:
            OnboardingSlumpStep(model: model, close: close)
        case .line:
            OnboardingLineStep(model: model, finish: finish, close: close)
        case .alertTest:
            OnboardingAlertStep(model: model, finish: finish)
        case .demo:
            OnboardingDemoStep(services: services, leave: model.leaveDemo)
        }
    }

    /// Cancel: nothing is saved.
    private func close() {
        model.close()
        onFinish()
    }

    private func finish() {
        Task {
            if await model.finish() {
                onFinish()
            }
        }
    }
}

extension View {
    /// `<flow>.<control>`, for UI tests.
    func onboardingIdentifier(_ control: String, kind: OnboardingFlowKind = .firstRun) -> some View {
        accessibilityIdentifier("\(kind.identifierPrefix).\(control)")
    }

    /// The way out of a recalibration on the steps without a cancel button.
    func recalibrationClose(_ kind: OnboardingFlowKind, action: @escaping () -> Void) -> some View {
        overlay(alignment: .topTrailing) {
            if kind == .recalibration {
                RoundTopButton(systemImage: "xmark", label: Text("Cancel"), action: action)
                    .foregroundStyle(AppColor.ink)
                    .onboardingIdentifier("close", kind: kind)
                    .padding(.trailing, 16)
                    .padding(.top, 4)
            }
        }
    }
}
