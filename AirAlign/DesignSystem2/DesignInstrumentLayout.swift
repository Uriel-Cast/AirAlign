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

nonisolated enum InstrumentLayout {
    static func clampedTilt(_ tilt: Double) -> Double {
        guard tilt.isFinite else { return 0 }
        return min(InstrumentGeometry.tiltRange.upperBound, max(InstrumentGeometry.tiltRange.lowerBound, tilt))
    }

    /// The head can lean, but the drop never leaves the screen.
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

    /// The value after dragging `translation` points from `start`. Down lowers the line.
    static func degrees(from start: Int, translation: CGFloat, geometry: InstrumentGeometry) -> Int {
        clamp(start + Int((translation / geometry.pointsPerDegree).rounded()))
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
