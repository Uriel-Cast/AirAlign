// O3 to O5: the two captures and the line.

import SwiftUI

/// O3: sit the way you want to sit.
struct OnboardingNeutralStep: View {
    let model: OnboardingModel
    /// Leaves the recalibration.
    let close: () -> Void

    var body: some View {
        if model.sensorState != .ready {
            OnboardingSensorStep(model: model) {
                cancelButton(on: .off)
            }
        } else {
            capture
        }
    }

    private var capture: some View {
        InstrumentScreen(
            model: InstrumentModel(limit: nil, showsValue: false, referenceFraction: 420.0 / 874),
            announcesStateChanges: false
        ) {
            if let rejection = model.rejection {
                BottomBlock(OnboardingRejectionCopy.title(rejection), message: OnboardingRejectionCopy.message(rejection)) {
                    AppButton("Try again", action: model.retry)
                        .onboardingIdentifier("retry", kind: model.kind)
                    cancelButton(on: .ground)
                }
            } else {
                BottomBlock(
                    Text("Sit the way you want to sit"),
                    message: Text("Look at the center of your screen without moving. This will be your zero.")
                ) {
                    cancelButton(on: .ground)
                }
            }
        }
        .overlay {
            if model.rejection == nil {
                OnboardingCountdown(seconds: model.capture.secondsLeft)
            }
        }
    }

    private func cancelButton(on surface: AppSurface) -> some View {
        AppButton("Cancel", kind: .secondary, on: surface) {
            if model.kind == .recalibration {
                close()
            } else {
                model.cancelCapture()
            }
        }
        .onboardingIdentifier("cancel", kind: model.kind)
    }
}

/// The big figure of O3.
private struct OnboardingCountdown: View {
    let seconds: Int

    @Environment(\.dynamicTypeSize) private var typeSize

    /// At accessibility sizes the instrument only takes the top of the screen.
    private var heightFraction: CGFloat { typeSize.isAccessibilitySize ? 0.17 : 250.0 / 874 }

    var body: some View {
        GeometryReader { proxy in
            Text(verbatim: "\(seconds)")
                .font(AppFont.font(.numeral, size: 120))
                .monospacedDigit()
                .foregroundStyle(AppColor.ink)
                .contentTransition(.numericText(countsDown: true))
                .accessibilityLabel(Text("Seconds left: \(seconds)"))
                .position(x: proxy.size.width / 2, y: proxy.size.height * heightFraction)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// O4: slump the way you usually do.
struct OnboardingSlumpStep: View {
    let model: OnboardingModel
    let close: () -> Void

    var body: some View {
        Group {
            if model.sensorState != .ready {
                OnboardingSensorStep(model: model) {
                    skipButton(on: .off)
                }
            } else {
                capture
            }
        }
        .recalibrationClose(model.kind, action: close)
    }

    private var capture: some View {
        InstrumentScreen(
            model: InstrumentModel(
                tilt: model.tilt,
                limit: nil,
                slumpMark: model.slumpMark,
                referenceFraction: 440.0 / 874
            ),
            announcesStateChanges: false
        ) {
            if let rejection = model.rejection {
                BottomBlock(OnboardingRejectionCopy.title(rejection), message: OnboardingRejectionCopy.message(rejection)) {
                    AppButton("Try again", action: model.retry)
                        .onboardingIdentifier("retry", kind: model.kind)
                    skipButton(on: .ground)
                }
            } else {
                BottomBlock(
                    Text("Now slump the way you usually do"),
                    message: model.capture.isCounting
                        ? Text("Like mid-afternoon. The ground rises with you.")
                        : Text("Let yourself go. I start measuring in a moment."),
                    footnote: model.capture.isCounting ? Text("Seconds left: \(model.capture.secondsLeft)") : nil
                ) {
                    skipButton(on: .ground)
                }
            }
        }
    }

    private func skipButton(on surface: AppSurface) -> some View {
        AppButton("Skip this step", kind: .secondary, on: surface, action: model.skipSlump)
            .onboardingIdentifier("skip", kind: model.kind)
    }
}

/// O5: drag the line to where it should be.
struct OnboardingLineStep: View {
    let model: OnboardingModel
    let finish: () -> Void
    let close: () -> Void

    @Environment(AppServices.self) private var services

    var body: some View {
        InstrumentScreen(
            model: InstrumentModel(
                limit: Double(model.threshold),
                showsValue: false,
                slumpMark: model.slumpMark,
                referenceFraction: 470.0 / 874
            ),
            limitAdjustment: LimitAdjustment(
                value: Binding(get: { model.threshold }, set: { model.threshold = $0 }),
                proposed: model.result?.thresholdDegrees,
                haptics: services.haptics
            )
        ) {
            BottomBlock(
                Text("Set your line"),
                message: message,
                footnote: model.saveFailed ? Text("I could not save your calibration. Try again.") : nil
            ) {
                AppButton("Use \(model.threshold)°", action: confirm)
                    .disabled(model.isSaving)
                    .onboardingIdentifier("useLine", kind: model.kind)
                AppButton("Repeat the measurement", kind: .plain, action: model.repeatMeasurement)
                    .onboardingIdentifier("repeat", kind: model.kind)
            }
        }
        .recalibrationClose(model.kind, action: close)
    }

    private var message: Text {
        guard let result = model.result else { return Text(verbatim: "") }
        let proposed = result.thresholdDegrees
        if result.warnings.contains(.slumpTooSmall) {
            return Text("Drag it. I suggest \(proposed)°. With the way you slump, I may not notice it well.")
        }
        if result.slumpedPitch == nil {
            return Text("Drag it. I suggest \(proposed)°.")
        }
        return Text("Drag it. I suggest \(proposed)°, halfway between sitting well and slumping.")
    }

    private func confirm() {
        switch model.kind {
        case .firstRun: model.showAlertTest()
        case .recalibration: finish()
        }
    }
}

/// What to say when a capture is not accepted.
enum OnboardingRejectionCopy {
    static func title(_ rejection: CalibrationRejection) -> Text {
        switch rejection {
        case .tooMuchMovement: Text("You moved a little")
        case .notEnoughSamples: Text("I could not read enough")
        }
    }

    static func message(_ rejection: CalibrationRejection) -> Text {
        switch rejection {
        case .tooMuchMovement: Text("Stay still and try again.")
        case .notEnoughSamples: Text("Check that you are wearing your AirPods and try again.")
        }
    }
}
