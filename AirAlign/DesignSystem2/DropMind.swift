// Small habits that make the drop look alive: where it looks, when it blinks, how
// happy it is to be touched and what it does when nothing happens.

import CoreGraphics

nonisolated struct DropMind: Sendable {
    enum Habit: Sendable, Equatable {
        case hop
        case wiggle
    }

    /// Where the eyes point, -1...1 on each axis.
    private(set) var gaze = CGVector.zero
    private(set) var isBlinking = false
    /// 1 right after being played with, then fading.
    private(set) var joy = 0.0

    private var glance = CGVector.zero
    private var untilGlance = 1.5
    private var untilBlink = 2.5
    private var blinkLeft = 0.0
    private var untilHabit = 4.0

    /// - Parameters:
    ///   - attention: Direction of the thing worth looking at, if there is one.
    ///   - isPlayed: A finger is on it.
    ///   - isIdle: Nothing is going on, so it may entertain itself.
    mutating func think(
        _ elapsed: Double, attention: CGVector?, isPlayed: Bool, isIdle: Bool
    ) -> Habit? {
        joy = isPlayed ? 1 : max(0, joy - elapsed * 0.7)

        untilGlance -= elapsed
        if untilGlance <= 0 {
            // Mostly it looks at you; now and then somewhere else.
            glance = Bool.random()
                ? .zero
                : CGVector(dx: Double.random(in: -1...1), dy: Double.random(in: -0.6...0.6))
            untilGlance = Double.random(in: 0.7...2.8)
        }
        let goal = attention ?? glance
        let ease = min(1, elapsed * 12)
        gaze.dx += (max(-1, min(1, goal.dx)) - gaze.dx) * ease
        gaze.dy += (max(-1, min(1, goal.dy)) - gaze.dy) * ease

        if blinkLeft > 0 {
            blinkLeft -= elapsed
        } else {
            untilBlink -= elapsed
            if untilBlink <= 0 {
                blinkLeft = 0.13
                // A quick second blink every so often.
                untilBlink = Int.random(in: 0..<5) == 0 ? 0.18 : Double.random(in: 1.8...4.8)
            }
        }
        isBlinking = blinkLeft > 0

        guard isIdle else {
            untilHabit = max(untilHabit, 3)
            return nil
        }
        untilHabit -= elapsed
        guard untilHabit <= 0 else { return nil }
        untilHabit = Double.random(in: 5...10)
        return Bool.random() ? .hop : .wiggle
    }
}
