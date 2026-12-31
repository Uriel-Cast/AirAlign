// What each switch looks like. Off it is an empty drop asleep, with its sign crossed
// out in a corner. On it fills with water and the sign takes the middle and acts.

import SwiftUI

nonisolated enum SettingsRockerKind: String, Sendable {
    case sound
    case vibration
    case notification
    case quiet

    var order: Int {
        switch self {
        case .sound, .quiet: 0
        case .vibration: 1
        case .notification: 2
        }
    }

    func symbol(isOn: Bool) -> String {
        switch self {
        case .sound: isOn ? "speaker.wave.3.fill" : "speaker.slash.fill"
        case .vibration: isOn ? "iphone.radiowaves.left.and.right" : "iphone.slash"
        case .notification: isOn ? "bell.fill" : "bell.slash.fill"
        case .quiet: isOn ? "moon.zzz.fill" : "moon"
        }
    }
}

struct SettingsRockerFace: View {
    let isOn: Bool
    let kind: SettingsRockerKind
    var order = 0

    /// Drawn on a 100 by 112 canvas and shown smaller, so that three fit on a narrow phone.
    private static let scale: CGFloat = 0.8

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Counts performances: one on arriving and one every time it is switched on.
    @State private var burst = 0

    var body: some View {
        ZStack {
            if isOn { marks }
            drop
        }
        .frame(width: 100, height: 112)
        .scaleEffect(Self.scale)
        .frame(width: 100 * Self.scale, height: 112 * Self.scale)
        .contentShape(.rect)
        .accessibilityHidden(true)
        .task {
            guard isOn, !reduceMotion else { return }
            // One after another, once the screen is up.
            try? await Task.sleep(for: .milliseconds(450 + 260 * order))
            burst += 1
        }
        .onChange(of: isOn) { _, on in
            if on, !reduceMotion { burst += 1 }
        }
    }

    private var outline: SettingsDropShape { SettingsDropShape() }

    private var drop: some View {
        DropVessel(level: isOn ? 1 : 0, outline: AnyShape(outline))
            .overlay { water }
            .overlay { edge }
            .overlay(alignment: .bottom) {
                if isOn {
                    sign
                        .padding(.bottom, 22)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                } else {
                    face.padding(.bottom, 24)
                }
            }
            .frame(width: 90, height: 100)
            .background(alignment: .bottom) {
                Ellipse()
                    .fill(.black.opacity(0.14))
                    .frame(width: 62, height: 10)
                    .blur(radius: 4)
                    .offset(y: 6)
            }
            .overlay(alignment: .bottomTrailing) {
                if !isOn { badge.offset(x: 7, y: 3) }
            }
            .overlay(alignment: .topTrailing) {
                if kind == .notification, isOn { unread }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.35), value: isOn)
            // A squash on every change.
            .keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? false : isOn) { view, squash in
                view.scaleEffect(x: 2 - squash, y: squash, anchor: .bottom)
            } keyframes: { _ in
                SpringKeyframe(0.86, duration: 0.14)
                SpringKeyframe(1.08, duration: 0.18)
                SpringKeyframe(1, duration: 0.3)
            }
            // The vibration drop really shakes.
            .keyframeAnimator(initialValue: 0.0, trigger: kind == .vibration ? burst : 0) { view, shake in
                view.offset(x: shake)
            } keyframes: { _ in
                LinearKeyframe(-7.0, duration: 0.06)
                LinearKeyframe(7, duration: 0.06)
                LinearKeyframe(-6, duration: 0.06)
                LinearKeyframe(6, duration: 0.06)
                LinearKeyframe(-4, duration: 0.06)
                LinearKeyframe(4, duration: 0.06)
                LinearKeyframe(0, duration: 0.08)
            }
    }

    /// Two slow swells inside, so that a drop that is on is never quite still.
    private var water: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || !isOn)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                outline.fill(LinearGradient(
                    colors: [.clear, .black.opacity(0.14)], startPoint: .top, endPoint: .bottom
                ))
                SettingsSwell(level: 0.46, phase: time * 1.7 + Double(order))
                    .fill(.white.opacity(0.14))
                SettingsSwell(level: 0.3, phase: -time * 2.3 + Double(order) * 2)
                    .fill(.black.opacity(0.1))
            }
            .clipShape(outline)
        }
        .opacity(isOn ? 1 : 0)
    }

    private var edge: some View {
        outline
            .stroke(AppColor.ref.opacity(0.5), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 7]))
            .opacity(isOn ? 0 : 1)
    }

    /// Large and white in the middle of the water.
    private var sign: some View {
        Image(systemName: kind.symbol(isOn: true))
            .font(.system(size: kind == .vibration ? 30 : 36, weight: .semibold))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.22), radius: 3, y: 2)
            .symbolEffect(.variableColor.iterative, options: .repeat(2), value: kind == .sound ? burst : 0)
            .symbolEffect(.bounce, options: .repeat(2), value: kind == .vibration ? burst : 0)
            .symbolEffect(.wiggle, options: .repeat(3), value: kind == .notification ? burst : 0)
            .frame(height: 46)
    }

    private var badge: some View {
        Image(systemName: kind.symbol(isOn: false))
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(AppColor.tagInk.opacity(0.5))
            .frame(width: 38, height: 38)
            .background(AppColor.tagFill, in: .circle)
            .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
    }

    /// Sound leaving, or the buzz at its sides.
    @ViewBuilder private var marks: some View {
        if kind == .sound || kind == .vibration {
            SettingsRockerMarks(isWave: kind == .sound)
                .stroke(AppColor.ref, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .frame(width: 118, height: 60)
                .offset(y: -4)
                .keyframeAnimator(initialValue: 1.0, trigger: burst) { view, spread in
                    view
                        .scaleEffect(spread)
                        .opacity(spread > 1 ? max(0.15, 1 - (spread - 1) * 3) : 1)
                } keyframes: { _ in
                    MoveKeyframe(0.86)
                    CubicKeyframe(1.22, duration: 0.38)
                    MoveKeyframe(0.86)
                    CubicKeyframe(1.22, duration: 0.38)
                    CubicKeyframe(1, duration: 0.2)
                }
        }
    }

    /// The dot a new notification leaves.
    private var unread: some View {
        Circle()
            .fill(Color(red: 0.93, green: 0.31, blue: 0.27))
            .frame(width: 18, height: 18)
            .overlay(Circle().stroke(AppColor.ground, lineWidth: 3))
            .offset(x: -8, y: 20)
            .keyframeAnimator(initialValue: 1.0, trigger: burst) { view, size in
                view.scaleEffect(size)
            } keyframes: { _ in
                MoveKeyframe(0)
                SpringKeyframe(1.5, duration: 0.3)
                SpringKeyframe(1, duration: 0.35)
            }
            .transition(.scale)
    }

    /// Asleep: it only shows while the drop is off.
    private var face: some View {
        VStack(spacing: 4) {
            HStack(spacing: 12) {
                eye
                eye
            }
            SettingsSmile()
                .stroke(AppColor.tagInk, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 16, height: 1)
        }
    }

    private var eye: some View {
        Capsule()
            .fill(AppColor.ink.opacity(0.55))
            .frame(width: 14, height: 3)
            .frame(height: 17)
    }
}

/// Water from `level` down, with a wave on top.
private nonisolated struct SettingsSwell: Shape {
    let level: Double
    let phase: Double

    func path(in rect: CGRect) -> Path {
        let surface = rect.maxY - rect.height * level
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for x in stride(from: rect.minX, through: rect.maxX + 3, by: 3) {
            path.addLine(to: CGPoint(x: x, y: surface + sin(x / rect.width * 2 * .pi + phase) * rect.height * 0.04))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Plump, with a soft tip and a flat seat, like the drop on the main screen.
private nonisolated struct SettingsDropShape: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: point(0.42, 0.06))
        path.addQuadCurve(to: point(0.58, 0.06), control: point(0.5, -0.03))
        path.addCurve(to: point(1, 0.62), control1: point(0.74, 0.18), control2: point(1, 0.38))
        path.addCurve(to: point(0.5, 1), control1: point(1, 0.87), control2: point(0.8, 1))
        path.addCurve(to: point(0, 0.62), control1: point(0.2, 1), control2: point(0, 0.87))
        path.addCurve(to: point(0.42, 0.06), control1: point(0, 0.38), control2: point(0.26, 0.18))
        path.closeSubpath()
        return path
    }
}

/// Arcs for sound, jagged strokes for a buzz, on both sides.
private nonisolated struct SettingsRockerMarks: Shape {
    let isWave: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for side: CGFloat in [-1, 1] {
            let x = rect.midX + side * (rect.width / 2 - 8)
            if isWave {
                for (reach, height) in [(CGFloat(0), CGFloat(9)), (7, 16)] {
                    path.move(to: CGPoint(x: x + side * reach, y: rect.midY - height))
                    path.addQuadCurve(
                        to: CGPoint(x: x + side * reach, y: rect.midY + height),
                        control: CGPoint(x: x + side * (reach + height * 0.55), y: rect.midY)
                    )
                }
            } else {
                path.move(to: CGPoint(x: x, y: rect.midY - 16))
                for step in 1...4 {
                    path.addLine(to: CGPoint(
                        x: x + side * (step.isMultiple(of: 2) ? 0 : 6),
                        y: rect.midY - 16 + CGFloat(step) * 8
                    ))
                }
            }
        }
        return path
    }
}

private nonisolated struct SettingsSmile: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY * 2))
        return path
    }
}
