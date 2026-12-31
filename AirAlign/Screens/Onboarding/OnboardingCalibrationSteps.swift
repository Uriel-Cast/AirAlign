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
            model: InstrumentModel(
                tilt: model.tilt, limit: nil, showsValue: false, referenceFraction: 310.0 / 874,
                holdProgress: model.capture.progress
            ),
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
                    message: model.isSteady
                        ? Text("Just like that. Stay still while the circle closes.")
                        : Text("I see you moving. Settle in, I wait for you."),
                    footnote: Text("Look at the middle of your screen.")
                ) {
                    CalibrationGauge(step: 1, capture: model.capture)
                    cancelButton(on: .ground)
                }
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
                referenceFraction: 270.0 / 874,
                holdProgress: model.capture.progress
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
                    message: coaching
                ) {
                    CalibrationGauge(step: 2, capture: model.capture)
                    skipButton(on: .ground)
                }
            }
        }
    }

    /// Says what is missing right now.
    private var coaching: Text {
        if model.capture.isCounting {
            return Text("There. Stay right there while the circle closes.")
        }
        if model.tilt < OnboardingModel.smallestSlump {
            return Text("Lower your head, like when you look at your phone.")
        }
        if !model.isSteady {
            return Text("Good, like that. Now hold it.")
        }
        return Text("Hold it there.")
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
                referenceFraction: 280.0 / 874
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

private extension CalibrationGauge {
    init(step: Int, capture: OnboardingCapture) {
        self.init(
            step: step, progress: capture.progress,
            secondsLeft: capture.secondsLeft, isCounting: capture.isCounting
        )
    }
}
