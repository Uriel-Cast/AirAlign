// The knurled thumb wheel for the wait, 10 to 90 seconds in notches of 5.

import SwiftUI
import UIKit

struct SettingsWaitWheel: View {
    /// A binding, not a value: the pan reports through the view as it was when the
    /// finger landed, and it must still read the current seconds. Setting it stores
    /// the value and clicks, once per notch.
    @Binding var seconds: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LanguageStore.self) private var language
    @State private var origin: Int?
    /// Distance of the ridges from the notch under the finger.
    @State private var residual: CGFloat = 0
    @State private var momentum: Task<Void, Never>?

    private var position: CGFloat {
        let notch = (seconds - PostureRules.waitRange.lowerBound) / PostureRules.waitStep
        return CGFloat(notch) * SettingsWheelLogic.pointsPerNotch + residual
    }

    var body: some View {
        ZStack {
            AppColor.groundDeep
            SettingsRidges(offset: position)
                .fill(AppColor.ink.opacity(0.4))
                .animation(reduceMotion ? nil : .snappy(duration: 0.12), value: position)
            LinearGradient(
                stops: [
                    .init(color: AppColor.groundDeep, location: 0),
                    .init(color: AppColor.groundDeep.opacity(0), location: 0.3),
                    .init(color: AppColor.groundDeep.opacity(0), location: 0.7),
                    .init(color: AppColor.groundDeep, location: 1),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            Rectangle()
                .fill(AppColor.ref)
                .frame(width: 6)
        }
        .frame(height: 64)
        .clipShape(.rect(cornerRadius: 14))
        .contentShape(.rect)
        .gesture(SettingsHorizontalPan(onBegan: began, onChanged: changed, onEnded: ended))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.string("I wait"))
        .accessibilityValue(language.string("\(seconds) seconds"))
        .accessibilityAdjustableAction { direction in
            momentum?.cancel()
            switch direction {
            case .increment: turn(to: SettingsWheelLogic.value(from: seconds, notches: 1))
            case .decrement: turn(to: SettingsWheelLogic.value(from: seconds, notches: -1))
            @unknown default: break
            }
        }
        .accessibilityIdentifier("settings.wheel.wait")
        .onDisappear { momentum?.cancel() }
    }

    private func began() {
        momentum?.cancel()
        origin = seconds
    }

    private func changed(translation: CGFloat) {
        let start = origin ?? seconds
        origin = start
        residual = SettingsWheelLogic.residual(from: start, translation: translation)
        turn(to: SettingsWheelLogic.value(from: start, translation: translation))
    }

    private func ended(velocity: CGFloat) {
        origin = nil
        residual = 0
        let extra = reduceMotion ? 0 : SettingsWheelLogic.momentumNotches(velocity: velocity)
        guard extra != 0 else { return }
        momentum = Task {
            var value = seconds
            for delay in SettingsWheelLogic.momentumDelays(count: abs(extra)) {
                try? await Task.sleep(for: .milliseconds(delay))
                let next = SettingsWheelLogic.value(from: value, notches: extra > 0 ? 1 : -1)
                guard !Task.isCancelled, next != value else { return }
                value = next
                turn(to: next)
            }
        }
    }

    private func turn(to value: Int) {
        guard value != seconds else { return }
        seconds = value
    }
}

/// Vertical ridges, one every notch, sliding with `offset`.
nonisolated struct SettingsRidges: Shape {
    var offset: CGFloat

    var animatableData: CGFloat {
        get { offset }
        set { offset = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let spacing = SettingsWheelLogic.pointsPerNotch
        var path = Path()
        // The notch under the marker sits half a ridge to the side, as on a real wheel.
        var x = (rect.midX + offset + spacing / 2).truncatingRemainder(dividingBy: spacing) - spacing
        while x < rect.maxX + spacing {
            path.addRoundedRect(
                in: CGRect(x: x - 2, y: rect.minY + 6, width: 4, height: max(0, rect.height - 12)),
                cornerSize: CGSize(width: 1.5, height: 1.5)
            )
            x += spacing
        }
        return path
    }
}

/// A pan that only starts sideways, so the panel still scrolls from the wheel and
/// the swipe back gesture does not take the drag.
struct SettingsHorizontalPan: UIGestureRecognizerRepresentable {
    let onBegan: () -> Void
    let onChanged: (CGFloat) -> Void
    /// Horizontal velocity in points per second.
    let onEnded: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let translation = recognizer.translation(in: recognizer.view).x
        switch recognizer.state {
        case .began:
            onBegan()
            onChanged(translation)
        case .changed:
            onChanged(translation)
        case .ended:
            onEnded(recognizer.velocity(in: recognizer.view).x)
        case .cancelled, .failed:
            onEnded(0)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }

        /// The scroll view and the swipe back wait until this one has given up.
        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            other is UIPanGestureRecognizer
        }
    }
}
