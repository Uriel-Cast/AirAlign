// How the thumb wheel turns finger movement into seconds.

import Foundation

nonisolated enum SettingsWheelLogic {
    /// Finger travel for one notch. It equals the spacing of the ridges.
    static let pointsPerNotch: CGFloat = 18
    /// The most notches a flick keeps turning on its own.
    static let maximumMomentum = 6
    /// Slower releases stop where the finger left them, points per second.
    static let momentumThreshold: CGFloat = 250

    private static var range: ClosedRange<Int> { PostureRules.waitRange }
    private static var step: Int { PostureRules.waitStep }

    /// The closest notch inside the range.
    static func snapped(_ seconds: Int) -> Int {
        let clamped = min(range.upperBound, max(range.lowerBound, seconds))
        let notches = (Double(clamped - range.lowerBound) / Double(step)).rounded()
        return range.lowerBound + Int(notches) * step
    }

    /// `notches` away from `seconds`, stopping at the ends.
    static func value(from seconds: Int, notches: Int) -> Int {
        snapped(snapped(seconds) + notches * step)
    }

    /// Whole notches covered by a drag. Dragging right waits longer.
    static func notches(for translation: CGFloat) -> Int {
        guard translation.isFinite else { return 0 }
        return Int((translation / pointsPerNotch).rounded())
    }

    static func value(from start: Int, translation: CGFloat) -> Int {
        value(from: start, notches: notches(for: translation))
    }

    /// How far the ridges sit from their notch while the finger is down. Past either
    /// end the wheel gives a little and resists.
    static func residual(from start: Int, translation: CGFloat) -> CGFloat {
        let moved = value(from: start, translation: translation)
        let travelled = CGFloat((moved - snapped(start)) / step) * pointsPerNotch
        let rest = translation - travelled
        let pushingPastTop = moved == range.upperBound && rest > 0
        let pushingPastBottom = moved == range.lowerBound && rest < 0
        guard pushingPastTop || pushingPastBottom else { return rest }
        let resisted = min(pointsPerNotch / 2, abs(rest) * 0.2)
        return rest < 0 ? -resisted : resisted
    }

    /// Extra notches after a release at `velocity` points per second.
    static func momentumNotches(velocity: CGFloat) -> Int {
        guard velocity.isFinite, abs(velocity) >= momentumThreshold else { return 0 }
        let notches = Int((velocity * 0.1 / pointsPerNotch).rounded())
        return min(maximumMomentum, max(-maximumMomentum, notches))
    }

    /// Pause before each of `count` momentum notches, in milliseconds: the wheel slows down.
    static func momentumDelays(count: Int) -> [Int] {
        guard count > 0 else { return [] }
        return (0..<count).map { 45 + 110 * $0 * $0 / max(1, count * count) }
    }
}
