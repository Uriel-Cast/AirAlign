// The body of the drop: a ring of points, each with its own weight, that keeps its
// volume. It lags, stretches, squashes, can be pulled by a finger, spills into a
// puddle and gathers itself again. Pure values, so it can be tested without a screen.

import CoreGraphics
import Foundation

nonisolated struct LiquidDrop: Sendable {
    static let pointCount = 48
    /// Height of one simulation step.
    private static let tick = 1.0 / 120

    /// What the drop is asked to do this frame.
    struct Input: Sendable {
        /// Where the middle of the drop wants to be.
        var target: CGPoint
        var radius: CGFloat
        /// 0 is light and upright, 1 is about to fall.
        var heaviness: Double = 0
        var isSpilled = false
        /// Where the puddle rests.
        var floor: CGFloat
        /// A finger that pulls the drop.
        var touch: CGPoint?
        /// The phone leaning to one side, -1...1: the top of the drop goes with it.
        var lean: Double = 0
        /// The phone being shaken, in points per second squared.
        var jolt: CGVector = .zero
    }

    /// A loose bit of water: a splash or a drip.
    struct Droplet: Sendable, Equatable {
        var position: CGPoint
        var velocity: CGVector
        var radius: CGFloat
        var life: Double
        var falls: Bool
    }

    /// The part of the surface a finger took hold of.
    private struct Grip: Sendable {
        var start: CGPoint
        /// Which way is out of the drop, where it was taken.
        var outward: CGVector
        var weights: [Double]
    }

    private(set) var center: CGPoint = .zero
    private(set) var velocity = CGVector.zero
    /// 0 is a drop, 1 is a puddle.
    private(set) var spill = 0.0
    private(set) var droplets: [Droplet] = []
    /// Seconds simulated, for breathing and currents.
    private(set) var time = 0.0
    /// How far the finger is pulling the surface, in radii.
    private(set) var stretch = 0.0
    /// The largest distance between a point and its place, in radii. Zero at rest.
    private(set) var agitation = 0.0
    private var points: [CGPoint] = []
    private var speeds: [CGVector] = []
    private var grip: Grip?
    /// Seconds left crouching before a hop.
    private var crouch = 0.0
    private var spillVelocity = 0.0
    private var wasSpilled = false
    private var leftover = 0.0

    private var isPlaced: Bool { !points.isEmpty }

    /// The middle of the body as it is now, which trails `center`.
    var middle: CGPoint {
        guard isPlaced else { return center }
        let sum = points.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        return CGPoint(x: sum.x / CGFloat(points.count), y: sum.y / CGFloat(points.count))
    }

    /// Jumps to the rest shape, for Reduce Motion and the first frame.
    mutating func settle(_ input: Input) {
        center = input.target
        velocity = .zero
        spill = input.isSpilled ? 1 : 0
        spillVelocity = 0
        wasSpilled = input.isSpilled
        points = rest(input)
        speeds = [CGVector](repeating: .zero, count: Self.pointCount)
        droplets = []
        grip = nil
        stretch = 0
        crouch = 0
        agitation = 0
    }

    mutating func advance(by elapsed: Double, _ input: Input) {
        guard isPlaced else {
            settle(input)
            return
        }
        if input.isSpilled != wasSpilled {
            wasSpilled = input.isSpilled
            input.isSpilled ? splash(input) : gather(input)
        }
        take(input)
        // A frame after a long stop must not explode the springs.
        leftover += min(max(elapsed, 0), 0.1)
        while leftover >= Self.tick {
            leftover -= Self.tick
            step(input)
        }
    }

    /// Something shook the drop, such as a tap. `strength` is in radii per second.
    mutating func poke(from angle: Double, strength: Double, radius: CGFloat = 80) {
        guard isPlaced else { return }
        for index in 0..<Self.pointCount {
            let own = Self.angle(index)
            let push = strength * radius * pow(max(0, cos(own - angle)), 6)
            speeds[index].dx -= push * cos(own)
            speeds[index].dy -= push * sin(own)
        }
    }

    /// Crouches and jumps, the way something alive would.
    mutating func hop() {
        guard grip == nil, spill < 0.1 else { return }
        crouch = 0.17
    }

    mutating func drip(from input: Input) {
        let middle = middle
        droplets.append(Droplet(
            position: CGPoint(x: middle.x + CGFloat.random(in: -0.3...0.3) * input.radius,
                              y: middle.y + input.radius * 0.9),
            velocity: CGVector(dx: 0, dy: 40),
            radius: input.radius * 0.14,
            life: 1.2,
            falls: true
        ))
    }

    /// Takes hold where the finger lands and lets go when it lifts.
    private mutating func take(_ input: Input) {
        guard let touch = input.touch else {
            grip = nil
            stretch = 0
            return
        }
        guard grip == nil else { return }
        let middle = middle
        let angle = atan2(touch.y - middle.y, touch.x - middle.x)
        grip = Grip(
            start: touch,
            outward: CGVector(dx: cos(angle), dy: sin(angle)),
            weights: (0..<Self.pointCount).map { index in
                pow((1 + cos(Self.angle(index) - angle)) / 2, 6)
            }
        )
    }

    private mutating func step(_ input: Input) {
        let dt = Self.tick
        let radius = max(input.radius, 1)
        time += dt

        var pull = CGVector.zero
        if let grip, let touch = input.touch {
            pull = CGVector(dx: touch.x - grip.start.x, dy: touch.y - grip.start.y)
            let length = hypot(pull.dx, pull.dy)
            let limit = radius * 1.7
            if length > limit { pull = CGVector(dx: pull.dx / length * limit, dy: pull.dy / length * limit) }
            stretch = hypot(pull.dx, pull.dy) / radius
        }

        let goal = CGPoint(x: input.target.x + pull.dx * 0.4, y: input.target.y + pull.dy * 0.4)
        velocity.dx += ((goal.x - center.x) * 110 - velocity.dx * 11) * dt
        velocity.dy += ((goal.y - center.y) * 110 - velocity.dy * 11) * dt
        center.x += velocity.dx * dt
        center.y += velocity.dy * dt

        if crouch > 0 {
            crouch -= dt
            if crouch <= 0 { velocity.dy -= radius * 6 }
        }

        spillVelocity += (((input.isSpilled ? 1 : 0) - spill) * 130 - spillVelocity * 15) * dt
        spill += spillVelocity * dt

        var places = rest(input)
        if let grip {
            // Pulled outwards it stretches. Pushed inwards it mostly moves along,
            // or the far side of the edge would fold over itself.
            let along = pull.dx * grip.outward.dx + pull.dy * grip.outward.dy
            let soften = along < 0 ? along * 0.75 : 0
            let tug = CGVector(dx: pull.dx - grip.outward.dx * soften, dy: pull.dy - grip.outward.dy * soften)
            let give = along < 0 ? 0.45 : 0.85
            for index in places.indices {
                places[index].x += tug.dx * grip.weights[index] * give
                places[index].y += tug.dy * grip.weights[index] * give
            }
        }

        // Pressure: squeezed here, it bulges there.
        let wanted = abs(Self.area(places))
        let missing = wanted > 1 ? max(-0.5, min(0.5, (wanted - abs(Self.area(points))) / wanted)) : 0

        let count = Self.pointCount
        var next = speeds
        var worst = 0.0
        for index in 0..<count {
            let left = (index + count - 1) % count
            let right = (index + 1) % count
            let angle = Self.angle(index)
            let off = CGVector(dx: points[index].x - places[index].x, dy: points[index].y - places[index].y)
            worst = max(worst, hypot(off.dx, off.dy) / radius)
            // The tip is loose and trails behind; the belly leads.
            let stiffness = 210 + 60 * sin(angle)
            // Neighbours drag each other along, so a dent travels round the edge.
            let waveX = (points[left].x - places[left].x) + (points[right].x - places[right].x) - 2 * off.dx
            let waveY = (points[left].y - places[left].y) + (points[right].y - places[right].y) - 2 * off.dy
            var normal = CGVector(dx: points[right].y - points[left].y, dy: points[left].x - points[right].x)
            let length = max(hypot(normal.dx, normal.dy), 0.001)
            normal = CGVector(dx: normal.dx / length, dy: normal.dy / length)
            // Shaking moves the top more than the bottom.
            let top = 0.5 - 0.5 * sin(angle)

            var ax = -off.dx * stiffness - speeds[index].dx * 8 + waveX * 550
            var ay = -off.dy * stiffness - speeds[index].dy * 8 + waveY * 550
            ax += (speeds[left].dx + speeds[right].dx - 2 * speeds[index].dx) * 7
            ay += (speeds[left].dy + speeds[right].dy - 2 * speeds[index].dy) * 7
            ax += normal.dx * missing * 150 * radius + input.jolt.dx * (0.35 + top)
            ay += normal.dy * missing * 150 * radius + input.jolt.dy * (0.35 + top)
            next[index].dx += ax * dt
            next[index].dy += ay * dt
        }
        speeds = next
        agitation = worst
        for index in 0..<count {
            points[index].x += speeds[index].dx * dt
            points[index].y += speeds[index].dy * dt
            // Never further from its place than this, whatever hits it.
            let off = CGVector(dx: points[index].x - places[index].x, dy: points[index].y - places[index].y)
            let distance = hypot(off.dx, off.dy)
            let limit = radius * 1.6
            if distance > limit {
                points[index] = CGPoint(x: places[index].x + off.dx / distance * limit,
                                        y: places[index].y + off.dy / distance * limit)
            }
        }

        for index in droplets.indices {
            if droplets[index].falls { droplets[index].velocity.dy += 1300 * dt }
            droplets[index].position.x += droplets[index].velocity.dx * dt
            droplets[index].position.y += droplets[index].velocity.dy * dt
            droplets[index].life -= dt
        }
        droplets.removeAll { $0.life <= 0 || ($0.falls && $0.velocity.dy > 0 && $0.position.y >= input.floor) }
    }

    private mutating func splash(_ input: Input) {
        let middle = middle
        for index in 0..<18 {
            let spread = Double(index) / 17 - 0.5
            droplets.append(Droplet(
                position: CGPoint(x: middle.x, y: middle.y + input.radius * 0.5),
                velocity: CGVector(dx: spread * 620, dy: -Double.random(in: 180...520)),
                radius: input.radius * CGFloat.random(in: 0.1...0.22),
                life: 1.4,
                falls: true
            ))
        }
        poke(from: -.pi / 2, strength: 4, radius: input.radius)
    }

    /// The bits of the puddle fly back into the drop.
    private mutating func gather(_ input: Input) {
        for index in 0..<12 {
            let spread = Double(index) / 11 - 0.5
            let start = CGPoint(x: input.target.x + spread * input.radius * 4, y: input.floor)
            droplets.append(Droplet(
                position: start,
                velocity: CGVector(dx: (input.target.x - start.x) * 2.6, dy: (input.target.y - start.y) * 2.6),
                radius: input.radius * 0.17,
                life: 0.38,
                falls: false
            ))
        }
        poke(from: .pi / 2, strength: 3, radius: input.radius)
    }

    static func angle(_ index: Int) -> Double {
        Double(index) / Double(pointCount) * 2 * .pi - .pi / 2
    }

    private static func area(_ points: [CGPoint]) -> CGFloat {
        var sum: CGFloat = 0
        for index in points.indices {
            let a = points[index]
            let b = points[(index + 1) % points.count]
            sum += a.x * b.y - b.x * a.y
        }
        return sum / 2
    }

    /// Where every point would sit if nothing had moved it, clockwise from the top.
    private func rest(_ input: Input) -> [CGPoint] {
        let radius = input.radius
        let heavy = min(1, max(0, input.heaviness))
        let spilled = min(1.08, max(0, spill))
        let crouched = crouch > 0 ? 1.0 : 0
        // Slow breathing: taller and thinner, then shorter and wider.
        let breath = sin(time * 1.7)
        let base = CGPoint(x: center.x, y: center.y + (input.floor - center.y) * spilled)
        return (0..<Self.pointCount).map { index in
            let angle = Self.angle(index)
            let (cosine, sine) = (cos(angle), sin(angle))
            let ripple = 1 + 0.011 * sin(time * 2.3 + angle * 3) + 0.007 * sin(time * 1.3 - angle * 2)
            var x = cosine * radius * (1 + 0.2 * heavy) * (1 - 0.018 * breath + 0.16 * crouched) * ripple
            var y = sine * radius * (1 - 0.15 * heavy) * (1 + 0.024 * breath - 0.2 * crouched) * ripple
            // The tip of a drop, lost as it gets heavy, and the sag under it.
            y -= pow(max(0, -sine), 10) * radius * 0.3 * (1 - heavy)
            y += pow(max(0, sine), 2) * radius * 0.22 * heavy
            x += input.lean * radius * 0.3 * (0.5 - 0.5 * sine)
            let puddle = CGPoint(x: cosine * radius * 1.85 * ripple, y: sine * radius * 0.3 * ripple)
            x += (puddle.x - x) * spilled
            y += (puddle.y - y) * spilled
            return CGPoint(x: base.x + x, y: base.y + y)
        }
    }

    /// The outline to draw, clockwise from the top.
    func outline(_ input: Input) -> [CGPoint] {
        isPlaced ? points : rest(input)
    }
}
