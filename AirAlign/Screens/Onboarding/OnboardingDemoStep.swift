// The demo screen: the instrument, a slider and a way out.

import SwiftUI

struct OnboardingDemoStep: View {
    let leave: () -> Void

    @State private var demo: OnboardingDemo

    init(services: AppServices, leave: @escaping () -> Void) {
        self.leave = leave
        _demo = State(initialValue: OnboardingDemo(services: services))
    }

    var body: some View {
        InstrumentScreen(model: instrument) {
            BottomBlock(
                word,
                message: message,
                footnote: Text("Demo. Nothing is saved. Here I wait \(OnboardingDemo.waitSeconds) seconds."),
                titleStyle: .stateWord,
                titleSize: 60,
                on: instrument.field.surface
            ) {
                slider
                AppButton("Exit demo", kind: .secondary, on: instrument.field.surface, action: leave)
                    .onboardingIdentifier("demo.exit")
            }
        }
        // Over the instrument, which a fold narrows.
        .overlay {
            DuoInstrumentArea { area in
                badge.frame(width: area.width)
            }
        }
        .task { await demo.run() }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                demo.tick()
            }
        }
        .onDisappear { demo.stop() }
    }

    private var instrument: InstrumentModel {
        var model = InstrumentModel(snapshot: demo.snapshot)
        model.referenceFraction = 260.0 / 874
        return model
    }

    private var badge: some View {
        Text("Demo")
            .appFont(.label)
            .foregroundStyle(AppColor.tagInk)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(AppColor.ref, in: .capsule)
            .overlay(Capsule().stroke(AppColor.outline, lineWidth: 1.5))
            .padding(.top, 4)
            .onboardingIdentifier("demo.badge")
    }

    private var slider: some View {
        Slider(value: $demo.tilt, in: OnboardingDemo.tiltRange) {
            Text("Head angle")
        }
        .tint(AppColor.ref)
        // Moving it while centering would become the new zero.
        .disabled(demo.snapshot.phase == .centering)
        .accessibilityValue(Text(verbatim: "\(Int(demo.tilt))°"))
        .onboardingIdentifier("demo.slider")
    }

    private var word: Text {
        switch demo.snapshot.phase {
        case .ready, .centering: Text("Look ahead")
        case .inRange: Text("In your range")
        case .lookingDown: Text("Looking down")
        case .alerted: Text("Lift your gaze")
        case .paused, .ended: Text("Paused")
        }
    }

    private var message: Text {
        switch demo.snapshot.phase {
        case .ready, .centering:
            Text("Centering.")
        case .inRange:
            Text("Move the slider to lower your head.")
        case .lookingDown:
            if let seconds = demo.snapshot.secondsToAlert {
                Text("Sounds in \(seconds) seconds.")
            } else {
                Text("Move the slider back.")
            }
        case .alerted:
            Text("That was the alert. Move the slider back.")
        case .paused, .ended:
            Text("Leave the demo and open it again.")
        }
    }
}
