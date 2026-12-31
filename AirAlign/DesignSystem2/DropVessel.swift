// A drop that holds a level of water, for places that show an amount or a yes.

import SwiftUI

/// Point on top, round underneath.
nonisolated struct TeardropShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width / 2, rect.height * 0.42)
        let center = CGPoint(x: rect.midX, y: rect.maxY - radius)
        let top = CGPoint(x: rect.midX, y: rect.minY)
        var path = Path()
        path.move(to: top)
        path.addCurve(
            to: CGPoint(x: center.x + radius, y: center.y),
            control1: CGPoint(x: top.x + radius * 0.2, y: top.y + radius * 0.35),
            control2: CGPoint(x: center.x + radius, y: center.y - radius * 0.75)
        )
        path.addArc(center: center, radius: radius, startAngle: .zero, endAngle: .degrees(180), clockwise: false)
        path.addCurve(
            to: top,
            control1: CGPoint(x: center.x - radius, y: center.y - radius * 0.75),
            control2: CGPoint(x: top.x - radius * 0.2, y: top.y + radius * 0.35)
        )
        return path
    }
}

/// Water up to `level`, with a surface that moves.
private nonisolated struct WaterShape: Shape {
    var level: Double
    var phase: Double

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let surface = rect.maxY - rect.height * min(1, max(0, level))
        let swell = level <= 0 || level >= 1 ? 0 : rect.height * 0.025
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for x in stride(from: rect.minX, through: rect.maxX + 3, by: 3) {
            path.addLine(to: CGPoint(x: x, y: surface + sin(x / rect.width * 2 * .pi + phase) * swell))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Fills the frame it is given.
struct DropVessel: View {
    var level: Double
    var color: Color = AppColor.dropCalm
    var empty: Color = AppColor.groundDeep
    var outline = AnyShape(TeardropShape())

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || level <= 0 || level >= 1)) { timeline in
            let phase = timeline.date.timeIntervalSinceReferenceDate * 2.4
            ZStack {
                outline.fill(empty)
                WaterShape(level: level, phase: phase)
                    .fill(color)
                    .clipShape(outline)
            }
        }
    }
}
