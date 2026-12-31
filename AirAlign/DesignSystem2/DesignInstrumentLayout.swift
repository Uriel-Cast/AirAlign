// Pure geometry and rules of the instrument, on top of `InstrumentGeometry`.

import Foundation
import CoreGraphics

/// What the instrument says in words, for VoiceOver.
nonisolated enum InstrumentStatus: Sendable, Equatable {
    case inRange
    case outOfRange
    case alert
    case off
}

nonisolated struct LadderTick: Sendable, Equatable, Identifiable {
    var degrees: Int
    var y: CGFloat

    var id: Int { degrees }
    var isMajor: Bool { degrees % 5 == 0 }
    var showsNumber: Bool { isMajor && degrees > 0 }
}

nonisolated enum InstrumentLayout {
    /// Ticks and labels never go above this, under the top bar. `clearance` is what a
    /// bar really covers at the top, for instruments that reach under it; the half
    /// height of a ladder number is added to it.
    static func ladderTopInset(height: CGFloat, clearance: CGFloat = 0) -> CGFloat {
        max(min(112, height * 0.3), clearance > 0 ? clearance + 12 : 0)
    }

    static func ladderTicks(_ geometry: InstrumentGeometry, topInset: CGFloat) -> [LadderTick] {
        InstrumentGeometry.ladderRange.compactMap { degrees in
            let y = geometry.y(forDegrees: Double(degrees))
            return y < topInset ? nil : LadderTick(degrees: degrees, y: y)
        }
    }

    static func clampedTilt(_ tilt: Double) -> Double {
        guard tilt.isFinite else { return 0 }
        return min(InstrumentGeometry.tiltRange.upperBound, max(InstrumentGeometry.tiltRange.lowerBound, tilt))
    }

    /// Height of the ground edge at `x`, rotated by `roll` degrees around (width / 2, R).
    static func edgeY(atX x: CGFloat, width: CGFloat, tilt: Double, roll: Double, geometry: InstrumentGeometry) -> CGFloat {
        let level = geometry.y(forDegrees: clampedTilt(tilt))
        let radians = clampedRoll(roll) * .pi / 180
        let offset = level - geometry.referenceY
        return geometry.referenceY + offset / CGFloat(cos(radians)) + (x - width / 2) * CGFloat(tan(radians))
    }

    /// The edge can turn, but never stands close to vertical.
    static func clampedRoll(_ roll: Double) -> Double {
        guard roll.isFinite else { return 0 }
        return min(60, max(-60, roll))
    }

    static func status(of model: InstrumentModel) -> InstrumentStatus {
        switch model.field {
        case .off: return .off
        case .alert: return .alert
        case .normal:
            if model.countdownProgress != nil { return .outOfRange }
            if let limit = model.limit, model.tilt > limit { return .outOfRange }
            return .inRange
        }
    }
}

/// What a limit drag should feel like.
nonisolated enum LimitFeedback: Sendable, Equatable {
    case none
    /// One more or one less degree.
    case step
    /// The drag landed on or went past the proposed line.
    case proposal
}

nonisolated enum LimitDragLogic {
    /// The whole degree under a drag, inside the allowed range.
    static func degrees(forY y: CGFloat, geometry: InstrumentGeometry) -> Int {
        clamp(Int(geometry.degrees(forY: y).rounded()))
    }

    /// The value after dragging `translation` points from `start`. Up raises the line.
    static func degrees(from start: Int, translation: CGFloat, geometry: InstrumentGeometry) -> Int {
        clamp(start + Int((-translation / geometry.pointsPerDegree).rounded()))
    }

    static func clamp(_ degrees: Int) -> Int {
        min(PostureRules.thresholdRange.upperBound, max(PostureRules.thresholdRange.lowerBound, degrees))
    }

    static func feedback(from old: Int, to new: Int, proposed: Int?) -> LimitFeedback {
        guard old != new else { return .none }
        guard let proposed else { return .step }
        let passed = (old < proposed && new >= proposed) || (old > proposed && new <= proposed)
        return passed ? .proposal : .step
    }
}
