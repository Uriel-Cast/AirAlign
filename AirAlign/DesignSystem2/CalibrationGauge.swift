// How far a calibration capture has got, as water filling a tube. While the user
// is not ready yet, a little of it sloshes to and fro: it is listening.

import SwiftUI

struct CalibrationGauge: View {
    /// 1 or 2: sitting well, then slumping.
    let step: Int
    let progress: Double
    let secondsLeft: Int
    let isCounting: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let height: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                (isCounting
                    ? Text("Calibrating, step \(step) of 2")
                    : Text("Waiting for you, step \(step) of 2"))
                    .appFont(.label)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(secondsLeft) s")
                    .appFont(.numeral)
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy, value: secondsLeft)
                    .opacity(isCounting ? 1 : 0.35)
                    // Each second that passes gives a beat.
                    .keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? 0 : secondsLeft) { view, scale in
                        view.scaleEffect(scale, anchor: .trailing)
                    } keyframes: { _ in
                        SpringKeyframe(1.22, duration: 0.12)
                        SpringKeyframe(1, duration: 0.3)
                    }
            }
            tube
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isCounting ? Text("Calibrating, step \(step) of 2") : Text("Waiting for you, step \(step) of 2"))
        .accessibilityValue(Text("Seconds left: \(secondsLeft)"))
    }

    private var tube: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                draw(&context, size: size, time: time)
            }
        }
        .frame(height: Self.height)
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize, time: Double) {
        let capsule = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2)
        context.fill(capsule, with: .color(AppColor.ink.opacity(0.09)))
        var inside = context
        inside.clip(to: capsule)

        let start: CGFloat
        let end: CGFloat
        if isCounting {
            start = -size.height
            end = max(size.height * 0.8, size.width * min(1, progress))
        } else {
            let width = size.width * 0.2
            start = (size.width - width) * (0.5 - 0.5 * cos(time * 2.2))
            end = start + width
        }

        var water = Path()
        water.move(to: CGPoint(x: start, y: 0))
        for y in stride(from: 0, through: size.height, by: 2) {
            water.addLine(to: CGPoint(x: end + sin(y / 6 + time * 7) * 4, y: y))
        }
        for y in stride(from: size.height, through: 0, by: -2) {
            let wave = isCounting ? 0 : sin(y / 6 - time * 7) * 4
            water.addLine(to: CGPoint(x: start + wave, y: y))
        }
        water.closeSubpath()
        inside.fill(water, with: .linearGradient(
            Gradient(colors: [AppColor.ref, AppColor.dropCalm]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
        ))

        inside.clip(to: water)
        // Light along the top and bubbles drifting to the front.
        inside.fill(
            Path(roundedRect: CGRect(x: 8, y: 4, width: max(0, size.width - 16), height: 5), cornerRadius: 2.5),
            with: .color(.white.opacity(0.35))
        )
        guard isCounting else { return }
        for index in 0..<10 {
            let seed = Double(index)
            let travel = (time * (0.16 + 0.03 * Double(index % 3)) + seed * 0.27).truncatingRemainder(dividingBy: 1)
            let radius = 2 + CGFloat(index % 3)
            let center = CGPoint(x: travel * end, y: size.height * (0.55 + 0.25 * sin(seed * 2.7 + time * 2)))
            inside.stroke(
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                with: .color(.white.opacity(0.7)), lineWidth: 1.2
            )
        }
    }
}

#Preview {
    VStack(spacing: 24) {
        CalibrationGauge(step: 1, progress: 0, secondsLeft: 6, isCounting: false)
        CalibrationGauge(step: 2, progress: 0.6, secondsLeft: 3, isCounting: true)
    }
    .padding()
}
