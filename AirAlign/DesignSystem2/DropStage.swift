// Holds the drop between frames and paints it: the body, the water inside it and
// the light on it.

import SwiftUI

/// Not observed: the timeline drives drawing.
final class DropStage {
    var drop = LiquidDrop()
    var touch: CGPoint?
    private var mind = DropMind()
    private var lastDate: Date?
    private var untilDrip = 0.0

    func draw(
        _ context: inout GraphicsContext, size: CGSize, scene: DropScene, at date: Date, isStill: Bool
    ) {
        let elapsed = lastDate.map { min(0.1, date.timeIntervalSince($0)) } ?? 0
        lastDate = date
        var input = scene.input
        input.touch = touch
        if isStill {
            drop.settle(input)
        } else {
            let phone = PhoneSlosh.shared.read(elapsed)
            input.lean = phone.lean
            input.jolt = phone.jolt
            drop.advance(by: elapsed, input)
            live(elapsed, scene: scene, input: input)
            dripIfWaiting(elapsed, scene: scene, input: input)
        }

        drawLimit(&context, size: size, scene: scene)
        drawHold(&context, scene: scene)
        let outline = drop.outline(input)
        let path = Self.smooth(outline)
        drawShadow(&context, path: path, radius: scene.radius)
        drawLiquid(&context, path: path, scene: scene)
        drawWater(&context, path: path, scene: scene, lean: input.lean)
        drawLight(&context, path: path, radius: scene.radius)
        drawFace(&context, path: path, scene: scene, input: input)
        if scene.mood == .asleep, !isStill {
            drawSleep(&context, path: path, radius: scene.radius)
        }
    }

    private func live(_ elapsed: Double, scene: DropScene, input: LiquidDrop.Input) {
        let middle = drop.middle
        var attention: CGVector?
        if let touch {
            attention = CGVector(
                dx: (touch.x - middle.x) / input.radius, dy: (touch.y - middle.y) / input.radius
            )
        } else if hypot(drop.velocity.dx, drop.velocity.dy) > 60 {
            attention = CGVector(dx: drop.velocity.dx / 200, dy: drop.velocity.dy / 200)
        }
        // While a pose is being held it keeps still, so as not to distract.
        let isIdle = scene.mood == .content && touch == nil && scene.model.holdProgress == nil
        switch mind.think(elapsed, attention: attention, isPlayed: touch != nil, isIdle: isIdle) {
        case .hop:
            drop.hop()
        case .wiggle:
            drop.poke(from: 0, strength: 1.4, radius: input.radius)
            drop.poke(from: .pi, strength: -1.4, radius: input.radius)
        case nil:
            break
        }
    }

    /// While the countdown runs, the drop loses water over the line.
    private func dripIfWaiting(_ elapsed: Double, scene: DropScene, input: LiquidDrop.Input) {
        guard scene.isLosingWater else {
            untilDrip = 0.2
            return
        }
        untilDrip -= elapsed
        if untilDrip <= 0 {
            drop.drip(from: input)
            untilDrip = 0.55
        }
    }

    private func drawLimit(_ context: inout GraphicsContext, size: CGSize, scene: DropScene) {
        guard let y = scene.limitY else { return }
        let color = scene.model.field == .alert ? AppColor.onAlert : AppColor.ink
        var line = Path()
        // A gentle wave: the line is water too.
        line.move(to: CGPoint(x: 0, y: y))
        for x in stride(from: 0, through: size.width, by: 6) {
            line.addLine(to: CGPoint(x: x, y: y + sin(x / 26 + drop.time * 1.6) * 2.5))
        }
        context.stroke(line, with: .color(color.opacity(0.45)), style: StrokeStyle(lineWidth: 2, dash: [2, 8], dashPhase: 0))
    }

    /// The ring that closes while the user holds a pose.
    private func drawHold(_ context: inout GraphicsContext, scene: DropScene) {
        guard let progress = scene.model.holdProgress else { return }
        let middle = drop.middle
        let radius = scene.radius * 1.42
        let box = CGRect(x: middle.x - radius, y: middle.y - radius, width: radius * 2, height: radius * 2)
        let style = StrokeStyle(lineWidth: 9, lineCap: .round)
        context.stroke(Path(ellipseIn: box), with: .color(AppColor.ink.opacity(0.1)), style: style)
        guard progress > 0 else { return }
        var arc = Path()
        arc.addArc(
            center: middle, radius: radius,
            startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * min(1, progress)), clockwise: false
        )
        context.stroke(arc, with: .color(AppColor.ref), style: style)
    }

    /// A soft shade under it, so it floats.
    private func drawShadow(_ context: inout GraphicsContext, path: Path, radius: CGFloat) {
        guard drop.spill < 0.6 else { return }
        let bounds = path.boundingRect
        let width = bounds.width * 0.62
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: radius * 0.1))
            layer.fill(
                Path(ellipseIn: CGRect(
                    x: bounds.midX - width / 2, y: bounds.maxY + radius * 0.12,
                    width: width, height: radius * 0.14
                )),
                with: .color(.black.opacity(0.11 * (1 - drop.spill)))
            )
        }
    }

    private func drawLiquid(_ context: inout GraphicsContext, path: Path, scene: DropScene) {
        let color = scene.liquid
        context.drawLayer { layer in
            // Blur, then cut at half alpha: neighbouring bits of water join into one.
            layer.addFilter(.alphaThreshold(min: 0.5, color: color))
            layer.addFilter(.blur(radius: scene.radius * 0.09))
            layer.drawLayer { water in
                water.fill(path, with: .color(.black))
                for droplet in drop.droplets {
                    water.fill(Self.circle(droplet.position, droplet.radius), with: .color(.black))
                }
                // What has dripped so far collects on the line.
                if scene.isLosingWater, let y = scene.limitY,
                   let progress = scene.model.countdownProgress, progress > 0 {
                    let width = scene.radius * (0.5 + 2.4 * progress)
                    let height = scene.radius * (0.16 + 0.14 * progress)
                    water.fill(
                        Path(ellipseIn: CGRect(x: drop.middle.x - width / 2, y: y - height / 2, width: width, height: height)),
                        with: .color(.black)
                    )
                }
            }
        }
    }

    /// What moves inside: depth, currents, a swell that tips with the phone and bubbles.
    private func drawWater(_ context: inout GraphicsContext, path: Path, scene: DropScene, lean: Double) {
        let radius = scene.radius
        let bounds = path.boundingRect
        var inside = context
        inside.clip(to: path)
        // Depth is the water's own color laid over itself, so amber never turns brown.
        var deep = inside
        deep.blendMode = .multiply
        let shade = scene.liquid
        deep.fill(path, with: .linearGradient(
            Gradient(colors: [shade.opacity(0), shade.opacity(0), shade.opacity(0.4)]),
            startPoint: CGPoint(x: bounds.midX, y: bounds.minY),
            endPoint: CGPoint(x: bounds.midX, y: bounds.maxY)
        ))
        inside.fill(path, with: .linearGradient(
            Gradient(colors: [.white.opacity(0.24), .white.opacity(0)]),
            startPoint: CGPoint(x: bounds.midX, y: bounds.minY),
            endPoint: CGPoint(x: bounds.midX, y: bounds.midY)
        ))

        // Currents drifting slowly through it.
        let currents: [(tint: Color, speed: Double, phase: Double)] = [
            (.white.opacity(0.28), 0.55, 0), (shade.opacity(0.5), 0.4, 2.3), (.white.opacity(0.2), 0.72, 4.1),
        ]
        for current in currents {
            let turn = drop.time * current.speed + current.phase
            let spot = CGPoint(
                x: bounds.midX + cos(turn) * bounds.width * 0.3,
                y: bounds.midY + sin(turn * 1.4) * bounds.height * 0.26
            )
            let reach = bounds.width * 0.4
            inside.fill(Self.circle(spot, reach), with: .radialGradient(
                Gradient(colors: [current.tint, current.tint.opacity(0)]),
                center: spot, startRadius: 0, endRadius: reach
            ))
        }

        // Two swells, one behind the other.
        let slope = lean * 0.35 + max(-0.3, min(0.3, drop.velocity.dx * 0.0012))
        for (level, pace, strength) in [(0.56, 1.9, 0.14), (0.66, -2.6, 0.18)] {
            var swell = Path()
            swell.move(to: CGPoint(x: bounds.minX, y: bounds.maxY))
            for x in stride(from: bounds.minX, through: bounds.maxX + 6, by: 6) {
                let wave = sin((x - bounds.minX) / max(radius, 1) * 2.4 + drop.time * pace)
                let height = radius * (0.055 + 0.12 * min(1, drop.agitation))
                let y = bounds.minY + bounds.height * level + wave * height - (x - bounds.midX) * slope
                swell.addLine(to: CGPoint(x: x, y: y))
            }
            swell.addLine(to: CGPoint(x: bounds.maxX, y: bounds.maxY))
            swell.closeSubpath()
            deep.fill(swell, with: .color(shade.opacity(strength)))
        }

        guard drop.spill < 0.5 else { return }
        for index in 0..<7 {
            let seed = Double(index)
            let rise = (drop.time * (0.09 + 0.025 * Double(index % 3)) + seed * 0.37)
                .truncatingRemainder(dividingBy: 1)
            let size = radius * (0.022 + 0.014 * Double(index % 3))
            let spot = CGPoint(
                x: bounds.midX + sin(seed * 2.4) * bounds.width * 0.3 + sin(drop.time * 1.5 + seed) * radius * 0.05,
                y: bounds.maxY - radius * 0.12 - rise * bounds.height * 0.75
            )
            inside.stroke(
                Self.circle(spot, size),
                with: .color(.white.opacity(0.55 * sin(rise * .pi))),
                lineWidth: 1.4
            )
        }
    }

    /// Light on water: a bright rim, the glint where it hits and the pool of light
    /// it makes on the far side.
    private func drawLight(_ context: inout GraphicsContext, path: Path, radius: CGFloat) {
        let bounds = path.boundingRect
        var inside = context
        inside.clip(to: path)
        inside.drawLayer { rim in
            rim.addFilter(.blur(radius: radius * 0.06))
            rim.stroke(path, with: .linearGradient(
                Gradient(colors: [.white.opacity(0.85), .white.opacity(0.08), .white.opacity(0.5)]),
                startPoint: CGPoint(x: bounds.minX, y: bounds.minY),
                endPoint: CGPoint(x: bounds.maxX, y: bounds.maxY)
            ), lineWidth: radius * 0.14)
        }
        guard drop.spill < 0.5 else { return }

        let pool = CGPoint(x: bounds.maxX - bounds.width * 0.3, y: bounds.maxY - bounds.height * 0.17)
        inside.fill(Self.circle(pool, radius * 0.5), with: .radialGradient(
            Gradient(colors: [.white.opacity(0.34), .white.opacity(0)]),
            center: pool, startRadius: 0, endRadius: radius * 0.5
        ))

        var glint = inside
        glint.translateBy(x: bounds.minX + bounds.width * 0.25, y: bounds.minY + bounds.height * 0.34)
        glint.rotate(by: .degrees(-38))
        glint.fill(
            Path(ellipseIn: CGRect(x: -radius * 0.2, y: -radius * 0.085, width: radius * 0.4, height: radius * 0.17)),
            with: .color(.white.opacity(0.85))
        )
        glint.fill(Self.circle(CGPoint(x: -radius * 0.3, y: radius * 0.02), radius * 0.045), with: .color(.white.opacity(0.8)))
    }

    private func drawSleep(_ context: inout GraphicsContext, path: Path, radius: CGFloat) {
        let bounds = path.boundingRect
        for index in 0..<3 {
            let rise = (drop.time * 0.28 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
            var bubble = context
            bubble.opacity = sin(rise * .pi)
            bubble.draw(
                Text(verbatim: "z")
                    .font(.system(size: radius * (0.18 + 0.16 * rise), weight: .bold, design: .rounded))
                    .foregroundStyle(AppColor.ink.opacity(0.6)),
                at: CGPoint(
                    x: bounds.maxX - radius * 0.2 + rise * radius * 0.45 + sin(rise * 7) * radius * 0.07,
                    y: bounds.minY + radius * 0.45 - rise * radius * 0.75
                )
            )
        }
    }

    private func drawFace(
        _ context: inout GraphicsContext, path: Path, scene: DropScene, input: LiquidDrop.Input
    ) {
        DropFace(
            mood: scene.mood, mind: mind, radius: input.radius, heaviness: input.heaviness,
            spill: min(1, max(0, drop.spill)), middle: drop.middle, bodyWidth: path.boundingRect.width,
            stretch: drop.stretch, agitation: drop.agitation
        ).draw(&context)
    }

    static func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    /// A closed curve through the midpoints of the outline.
    static func smooth(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first, let last = points.last else { return path }
        func middle(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        }
        path.move(to: middle(last, first))
        for (index, point) in points.enumerated() {
            path.addQuadCurve(to: middle(point, points[(index + 1) % points.count]), control: point)
        }
        path.closeSubpath()
        return path
    }
}
