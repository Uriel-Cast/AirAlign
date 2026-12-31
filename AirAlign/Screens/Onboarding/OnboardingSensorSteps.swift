// O1, O2 and what is shown whenever the sensor cannot give data.

import SwiftUI
import UIKit

/// O1: an example of the instrument past the line.
struct OnboardingWelcomeStep: View {
    let model: OnboardingModel

    var body: some View {
        InstrumentScreen(
            model: InstrumentModel(tilt: 19, limit: 12, field: .alert, referenceFraction: 350.0 / 874),
            announcesStateChanges: false
        ) {
            BottomBlock(
                Text("You can't see your own posture"),
                message: Text("Your AirPods can notice it. When you lower your head, the ground rises. If it stays past your line for a while, it sounds."),
                footnote: Text("It only measures the angle of your head. This is not a medical device."),
                titleSize: 58,
                on: .alert
            ) {
                AppButton("Continue", on: .alert, action: model.showConnect)
                    .onboardingIdentifier("continue")
            }
        }
    }
}

/// O2: connection and permission, live.
struct OnboardingConnectStep: View {
    let model: OnboardingModel

    var body: some View {
        if model.sensorState == .ready {
            ready
        } else {
            OnboardingSensorStep(model: model) {
                if case .waiting = model.sensorState {
                    AppButton("Continue", on: .off, action: model.startCalibration)
                        .disabled(true)
                        .onboardingIdentifier("continue")
                }
                demoButton(on: .off)
            }
        }
    }

    private var ready: some View {
        InstrumentScreen(
            model: InstrumentModel(
                tilt: model.tilt,
                limit: nil,
                showsValue: false,
                referenceFraction: 420.0 / 874
            ),
            announcesStateChanges: false
        ) {
            BottomBlock(
                Text("\(model.deviceName ?? "AirPods") connected"),
                message: Text("Your head moves the horizon. The data never leaves your iPhone.")
            ) {
                AppButton("Continue", action: model.startCalibration)
                    .onboardingIdentifier("continue")
                demoButton(on: .ground)
            }
        }
    }

    private func demoButton(on surface: AppSurface) -> some View {
        AppButton("Try without AirPods", kind: .plain, on: surface, action: model.showDemo)
            .onboardingIdentifier("demo")
    }
}

/// The gray instrument with what is missing: permission, headphones or data.
struct OnboardingSensorStep<Extra: View>: View {
    let model: OnboardingModel
    @ViewBuilder var extra: Extra

    @Environment(LanguageStore.self) private var language
    @Environment(\.openURL) private var openURL

    var body: some View {
        InstrumentScreen(
            model: InstrumentModel(
                limit: nil,
                field: .off,
                flagText: flag,
                showsValue: false,
                referenceFraction: 420.0 / 874
            )
        ) {
            BottomBlock(title, message: message, footnote: footnote, on: .off) {
                action
                extra
            }
        }
    }

    private var flag: String {
        switch model.sensorState {
        case .needsPermission, .denied, .restricted: language.string("Needs your permission")
        case .waiting(hasDevice: false): language.string("No AirPods")
        case .unsupported, .waiting, .ready: language.string("No signal")
        }
    }

    private var title: Text {
        switch model.sensorState {
        case .unsupported:
            Text("No head motion here")
        case .needsPermission:
            if let name = model.deviceName {
                Text("\(name) connected")
            } else {
                Text("Looking for your AirPods")
            }
        case .denied:
            Text("Motion access is off")
        case .restricted:
            Text("Motion access is restricted")
        case .waiting(let hasDevice):
            hasDevice ? Text("Waiting for head motion") : Text("Looking for your AirPods")
        case .ready:
            Text(verbatim: "")
        }
    }

    // VERIFY before release: Apple's current list of headphones that report head motion.
    // The copy names no models on purpose.
    private var message: Text {
        switch model.sensorState {
        case .unsupported:
            Text("This device cannot read head motion from headphones.")
        case .needsPermission:
            Text("To read how you move your head, iOS will ask you. The data never leaves your iPhone.")
        case .denied:
            Text("AirAlign reads the angle of your head from your AirPods to tell when you are looking down. Allow Motion & Fitness for AirAlign in Settings.")
        case .restricted:
            Text("This iPhone does not let apps read motion. Check Screen Time or your device management.")
        case .waiting(hasDevice: false):
            Text("Put in AirPods or Beats with head tracking sensors and connect them to this iPhone.")
        case .waiting:
            Text("\(model.deviceName ?? "AirPods") is connected but sends no head motion yet. Wear them. They need head tracking sensors.")
        case .ready:
            Text(verbatim: "")
        }
    }

    private var footnote: Text? {
        model.sensorState == .needsPermission && model.deviceName == nil
            ? Text("You need AirPods or Beats with head tracking sensors.")
            : nil
    }

    @ViewBuilder private var action: some View {
        switch model.sensorState {
        case .needsPermission:
            AppButton("Allow motion", on: .off) {
                Task { await model.requestPermission() }
            }
            .onboardingIdentifier("allow", kind: model.kind)
        case .denied, .restricted:
            AppButton("Open Settings", on: .off) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
            .onboardingIdentifier("openSettings", kind: model.kind)
        case .unsupported, .waiting, .ready:
            EmptyView()
        }
    }
}
