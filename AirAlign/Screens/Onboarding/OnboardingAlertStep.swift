// O6: the real alert, heard once before it matters.

import SwiftUI

struct OnboardingAlertStep: View {
    let model: OnboardingModel
    let finish: () -> Void

    @Environment(LanguageStore.self) private var language

    var body: some View {
        InstrumentScreen(model: instrument, announcesStateChanges: model.playedChannels == nil) {
            if let channels = model.playedChannels {
                heard(channels)
            } else {
                waiting
            }
        }
    }

    private var surface: AppSurface { instrument.field.surface }

    private var instrument: InstrumentModel {
        let limit = Double(model.threshold)
        let fraction = 420.0 / 874
        // The alert ground stays while the question about it is up.
        if model.playedChannels != nil {
            return InstrumentModel(
                tilt: model.tilt,
                limit: limit,
                field: .alert,
                countdownProgress: 1,
                showsValue: model.sensorState == .ready,
                referenceFraction: fraction
            )
        }
        guard model.sensorState == .ready else {
            return InstrumentModel(
                limit: nil,
                field: .off,
                flagText: language.string("No signal"),
                showsValue: false,
                referenceFraction: fraction
            )
        }
        return InstrumentModel(
            tilt: model.tilt,
            limit: limit,
            countdownProgress: model.trigger.progress > 0 ? model.trigger.progress : nil,
            referenceFraction: fraction
        )
    }

    private var waiting: some View {
        BottomBlock(
            Text("Now let your head drop"),
            message: model.sensorState == .ready
                ? Text("Stay past your line for 3 seconds and I play the alert. Day to day I wait \(model.waitSeconds) seconds.")
                : Text("I am not getting head motion. Wear your AirPods, or play the alert with the button."),
            footnote: failure,
            on: surface
        ) {
            AppButton("Play it now", kind: .secondary, on: surface, action: model.playAlertNow)
                .onboardingIdentifier("playAlert")
            AppButton("Start without testing", kind: .plain, on: surface, action: finish)
                .disabled(model.isSaving)
                .onboardingIdentifier("skipTest")
        }
    }

    private func heard(_ channels: AlertChannels) -> some View {
        BottomBlock(
            title(channels),
            message: message(channels),
            footnote: failure ?? Text("Sound: \(soundName)"),
            titleSize: 64,
            on: surface
        ) {
            AppButton("Yes, start", on: surface, action: finish)
                .disabled(model.isSaving)
                .onboardingIdentifier("start")
            AppButton("Change sound", kind: .plain, on: surface, action: model.changeSound)
                .accessibilityValue(Text(verbatim: soundName))
                .onboardingIdentifier("changeSound")
        }
    }

    /// Only what really played is claimed.
    private func title(_ channels: AlertChannels) -> Text {
        if channels.contains(.sound) { return Text("Did you hear it?") }
        if channels.contains(.vibration) { return Text("Did you feel it?") }
        return Text("Nothing played")
    }

    private func message(_ channels: AlertChannels) -> Text {
        if channels.contains(.sound) {
            return Text("That is how it sounds when the ground passes your line. Day to day I wait \(model.waitSeconds) seconds.")
        }
        if channels.contains(.vibration) {
            return Text("There was no sound, only vibration. Day to day I wait \(model.waitSeconds) seconds.")
        }
        return Text("Neither sound nor vibration played. You can change this in Settings.")
    }

    private var failure: Text? {
        model.saveFailed ? Text("I could not save your calibration. Try again.") : nil
    }

    private var soundName: String {
        switch model.sound {
        case .drop: language.string("Drop")
        case .wood: language.string("Wood")
        case .bell: language.string("Bell")
        }
    }
}
