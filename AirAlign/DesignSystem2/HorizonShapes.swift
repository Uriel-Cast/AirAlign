// Shapes of the instrument: the two fields, the ground edge and the fixed wings.

import SwiftUI

/// One side of the horizon. Both sides share the same edge, so a layer masked by
/// `.sky` and another masked by `.ground` meet exactly, also while animating.
nonisolated struct HorizonShape: Shape {
    nonisolated enum Side: Sendable {
        case sky
        case ground
    }

    var side: Side
    var tilt: Double
    var roll: Double
    var referenceFraction: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(tilt, roll) }
        set {
            tilt = newValue.first
            roll = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let geometry = InstrumentGeometry(height: rect.height, referenceFraction: referenceFraction)
        let edge = geometry.y(forDegrees: InstrumentLayout.clampedTilt(tilt))
        let extent = 2 * (rect.width + rect.height)
        let field = CGRect(
            x: rect.midX - extent,
            y: side == .ground ? edge : edge - extent,
            width: 2 * extent,
            height: extent
        )
        let pivot = CGPoint(x: rect.midX, y: geometry.referenceY)
        let rotation = CGAffineTransform(translationX: pivot.x, y: pivot.y)
            .rotated(by: InstrumentLayout.clampedRoll(roll) * .pi / 180)
            .translatedBy(x: -pivot.x, y: -pivot.y)
        return Path(field).applying(rotation)
    }
}

/// The two wings of the fixed reference, around `(midX, y)`.
nonisolated struct WingsShape: Shape {
    var y: CGFloat
    /// Distance from the center to the outer tip.
    var halfSpan: CGFloat = 96

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for side: CGFloat in [-1, 1] {
            let tip = rect.midX + side * halfSpan
            let elbow = tip - side * halfSpan * 50 / 96
            path.move(to: CGPoint(x: tip, y: y))
            path.addLine(to: CGPoint(x: elbow, y: y))
            path.addLine(to: CGPoint(x: elbow - side * halfSpan * 14 / 96, y: y + halfSpan * 14 / 96))
        }
        return path
    }
}

/// A horizontal line across the whole width, or part of it.
nonisolated struct LevelLine: Shape {
    var y: CGFloat
    var from: CGFloat = 0
    /// `nil` runs to the right edge.
    var to: CGFloat?

    var animatableData: CGFloat {
        get { y }
        set { y = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: from, y: y))
        path.addLine(to: CGPoint(x: to ?? rect.maxX, y: y))
        return path
    }
}

/// The diagonal black stripes of the hazard band.
nonisolated struct HazardStripes: Shape {
    func path(in rect: CGRect) -> Path {
        let width: CGFloat = 17
        let period: CGFloat = 34
        var path = Path()
        var x = rect.minX - rect.height - period
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + width, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + width + rect.height, y: rect.minY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            path.closeSubpath()
            x += period
        }
        return path
    }
}
