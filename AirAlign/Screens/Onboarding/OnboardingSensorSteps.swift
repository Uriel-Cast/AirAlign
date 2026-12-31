// O1, O2 and what is shown whenever the sensor cannot give data.

import SwiftUI
import UIKit

/// O1: meet the drop. It can be touched.
struct OnboardingWelcomeStep: View {
    let model: OnboardingModel

    var body: some View {
        InstrumentScreen(
            model: InstrumentModel(limit: nil, showsValue: false, referenceFraction: 300.0 / 874),
            announcesStateChanges: false
        ) {
            BottomBlock(
                Text("You can't see your own posture"),
                message: Text("This drop can. It stays whole while your head is up, and spills if you leave it down too long. Touch it."),
                footnote: Text("It only measures the angle of your head. This is not a medical device.")
            ) {
                AppButton("Continue", action: model.showConnect)
                    .onboardingIdentifier("continue")
            }
        }
    }
}

/// O2: waking the drop. Each step ticks off as it happens.
struct OnboardingConnectStep: View {
    let model: OnboardingModel

    @State private var isRouted = false
    @State private var isSlow = false
    @State private var isAskingWhich = false

    var body: some View {
        switch model.sensorState {
        case .unsupported, .denied, .restricted:
            OnboardingSensorStep(model: model) {
                demoButton(on: .off)
            }
        case .needsPermission, .waiting, .ready:
            checklist
        }
    }

    private var isAllowed: Bool { model.sensorState != .needsPermission }
    private var isHere: Bool { isRouted || model.deviceName != nil }
    private var isFollowing: Bool { model.sensorState == .ready && model.hasMoved }

    private var checklist: some View {
        InstrumentScreen(
            model: InstrumentModel(
                tilt: model.sensorState == .ready ? model.tilt : 0,
                limit: nil,
                field: model.sensorState == .ready ? .normal : .off,
                showsValue: false,
                referenceFraction: 270.0 / 874
            ),
            announcesStateChanges: false
        ) {
            BottomBlock(
                isFollowing ? Text("Your drop is awake") : Text("Put your AirPods in"),
                message: isFollowing
                    ? Text("It follows your head. The data never leaves your iPhone.")
                    : Text("Your drop wakes up when it can feel your head."),
                footnote: isSlow && !isFollowing
                    ? Text("Take them out of the case and into your ears. Playing on your Mac or iPad? Bring them here.")
                    : nil,
                on: model.sensorState == .ready ? .ground : .off
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    row(Text("Motion access allowed"), isDone: isAllowed)
                    HStack(spacing: 8) {
                        row(Text("AirPods on this iPhone"), isDone: isHere)
                        Spacer(minLength: 0)
                        whichButton
                    }
                    row(Text("Move your head: I follow you"), isDone: isFollowing)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 6)
                buttons
            }
        }
        .sheet(isPresented: $isAskingWhich) {
            HeadphonesGuide()
                .foregroundStyle(AppColor.onGround)
                .presentationBackground(AppColor.ground)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sensoryFeedback(.success, trigger: isFollowing) { _, done in done }
        .sensoryFeedback(.impact(weight: .light), trigger: isHere) { _, done in done }
        .task {
            while !Task.isCancelled {
                isRouted = BluetoothOutput.isActive
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(7))
            isSlow = true
        }
    }

    @ViewBuilder private var buttons: some View {
        if !isAllowed {
            AppButton("Allow motion", on: .off) {
                Task { await model.requestPermission() }
            }
            .onboardingIdentifier("allow", kind: model.kind)
        } else {
            if !isHere {
                RoutePickerButton()
                    .onboardingIdentifier("route")
            }
            AppButton("Continue", on: model.sensorState == .ready ? .ground : .off, action: model.startCalibration)
                .disabled(!isFollowing)
                .onboardingIdentifier("continue")
        }
        demoButton(on: model.sensorState == .ready ? .ground : .off)
    }

    private var whichButton: some View {
        Button {
            isAskingWhich = true
        } label: {
            Text("Which ones?")
                .appFont(.label)
                .underline()
                .frame(minHeight: 32)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Which AirPods work?"))
        .onboardingIdentifier("headphones")
    }

    private func row(_ text: Text, isDone: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: isDone ? "drop.fill" : "drop")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(isDone ? AppColor.dropCalm : AppColor.ink.opacity(0.4))
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: isDone)
            text.appFont(.sentence)
        }
        .opacity(isDone ? 1 : 0.7)
        .animation(.snappy, value: isDone)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? Text("Done") : Text("Pending"))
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
                referenceFraction: 290.0 / 874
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
