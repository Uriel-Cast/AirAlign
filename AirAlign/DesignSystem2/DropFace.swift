// The face of the drop, which says how it feels before any word does.

import SwiftUI

struct DropFace {
    let mood: DropMood
    let mind: DropMind
    let radius: CGFloat
    let heaviness: Double
    let spill: Double
    let middle: CGPoint
    let bodyWidth: CGFloat
    let stretch: Double
    let agitation: Double

    private enum Expression {
        /// Its usual face for the mood.
        case plain
        /// Being pulled.
        case surprised
        /// Just played with.
        case delighted
        /// Shaken hard.
        case dizzy
    }

    private var expression: Expression {
        guard mood != .asleep, mood != .spilled else { return .plain }
        if stretch > 0.3 { return .surprised }
        if mind.joy > 0.35 { return .delighted }
        if agitation > 0.6 { return .dizzy }
        return .plain
    }

    private var ink: Color { .black.opacity(0.82) }
    private var stroke: StrokeStyle { StrokeStyle(lineWidth: radius * 0.055, lineCap: .round, lineJoin: .round) }

    func draw(_ context: inout GraphicsContext) {
        // The face squashes and widens with the body.
        let wide = max(0.85, min(1.25, bodyWidth / max(radius * 2, 1)))
        let center = CGPoint(
            x: middle.x + mind.gaze.dx * radius * 0.07,
            y: middle.y + radius * (0.08 + 0.2 * heaviness) * (1 - spill) + mind.gaze.dy * radius * 0.05
        )
        let gap = radius * (0.33 * wide + 0.18 * spill)
        let eye = radius * 0.155 * (1 - 0.3 * spill) * (expression == .surprised ? 1.18 : 1)

        for side: CGFloat in [-1, 1] {
            drawEye(&context, at: CGPoint(x: center.x + side * gap, y: center.y), size: eye, side: side)
        }
        if expression == .delighted {
            for side: CGFloat in [-1, 1] {
                let cheek = CGPoint(x: center.x + side * gap * 1.45, y: center.y + radius * 0.2)
                context.fill(
                    Path(ellipseIn: CGRect(x: cheek.x - eye * 0.75, y: cheek.y - eye * 0.42, width: eye * 1.5, height: eye * 0.84)),
                    with: .color(Color(red: 1, green: 0.55, blue: 0.62).opacity(0.9 * mind.joy))
                )
            }
        }
        drawMouth(&context, at: CGPoint(x: center.x, y: center.y + radius * 0.27 * (1 - 0.4 * spill)))
    }

    private func drawEye(_ context: inout GraphicsContext, at center: CGPoint, size eye: CGFloat, side: CGFloat) {
        var line = Path()
        if expression == .delighted {
            line.move(to: CGPoint(x: center.x - eye, y: center.y + eye * 0.3))
            line.addQuadCurve(to: CGPoint(x: center.x + eye, y: center.y + eye * 0.3), control: CGPoint(x: center.x, y: center.y - eye))
            context.stroke(line, with: .color(ink), style: stroke)
            return
        }
        if expression == .dizzy {
            line.move(to: CGPoint(x: center.x + side * eye * 0.7, y: center.y - eye * 0.7))
            line.addLine(to: CGPoint(x: center.x - side * eye * 0.5, y: center.y))
            line.addLine(to: CGPoint(x: center.x + side * eye * 0.7, y: center.y + eye * 0.7))
            context.stroke(line, with: .color(ink), style: stroke)
            return
        }
        if mood == .asleep || mind.isBlinking {
            line.move(to: CGPoint(x: center.x - eye, y: center.y))
            line.addQuadCurve(to: CGPoint(x: center.x + eye, y: center.y), control: CGPoint(x: center.x, y: center.y + eye))
            context.stroke(line, with: .color(ink), style: stroke)
            return
        }
        let white = mood == .spilled ? eye * 1.1 : eye
        context.fill(DropStage.circle(center, white), with: .color(.white))
        // Heavy, it looks down at the line; spilled, it looks up at you.
        let droop = mood == .spilled ? -0.3 : max(0, heaviness - 0.4) * 0.6
        let look = CGPoint(
            x: center.x + white * 0.36 * mind.gaze.dx,
            y: center.y + white * 0.36 * max(-1, min(1, mind.gaze.dy + droop))
        )
        context.fill(DropStage.circle(look, white * 0.58), with: .color(ink))
        context.fill(
            DropStage.circle(CGPoint(x: look.x - white * 0.2, y: look.y - white * 0.2), white * 0.19),
            with: .color(.white)
        )
        context.fill(
            DropStage.circle(CGPoint(x: look.x + white * 0.2, y: look.y + white * 0.18), white * 0.09),
            with: .color(.white.opacity(0.8))
        )
    }

    private func drawMouth(_ context: inout GraphicsContext, at center: CGPoint) {
        let width = radius * 0.17
        var mouth = Path()
        switch (expression, mood) {
        case (.surprised, _), (.plain, .worried):
            let open = expression == .surprised ? 1.25 : 0.9
            mouth.addEllipse(in: CGRect(
                x: center.x - width * open / 2, y: center.y - width * 0.3, width: width * open, height: width * open
            ))
        case (.delighted, _):
            mouth.move(to: CGPoint(x: center.x - width * 1.1, y: center.y))
            mouth.addQuadCurve(to: CGPoint(x: center.x + width * 1.1, y: center.y), control: CGPoint(x: center.x, y: center.y + width * 2))
            mouth.closeSubpath()
            context.fill(mouth, with: .color(ink))
        case (.dizzy, _):
            mouth.move(to: CGPoint(x: center.x - width, y: center.y + width * 0.2))
            for step in 1...4 {
                mouth.addLine(to: CGPoint(
                    x: center.x - width + width * CGFloat(step) / 2,
                    y: center.y + width * (step.isMultiple(of: 2) ? 0.2 : -0.2)
                ))
            }
        case (.plain, .content):
            mouth.move(to: CGPoint(x: center.x - width, y: center.y))
            mouth.addQuadCurve(to: CGPoint(x: center.x + width, y: center.y), control: CGPoint(x: center.x, y: center.y + width))
        case (.plain, .spilled):
            mouth.move(to: CGPoint(x: center.x - width, y: center.y + width * 0.6))
            mouth.addQuadCurve(to: CGPoint(x: center.x + width, y: center.y + width * 0.6), control: CGPoint(x: center.x, y: center.y - width * 0.5))
        case (.plain, .asleep):
            mouth.move(to: CGPoint(x: center.x - width * 0.4, y: center.y))
            mouth.addLine(to: CGPoint(x: center.x + width * 0.4, y: center.y))
        }
        context.stroke(mouth, with: .color(ink), style: stroke)
    }
}
