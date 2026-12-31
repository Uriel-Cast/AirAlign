import CoreGraphics
import Testing
@testable import AirAlign

struct DesignLiquidDropTests {
    private func input(y: CGFloat = 200, spilled: Bool = false) -> LiquidDrop.Input {
        LiquidDrop.Input(target: CGPoint(x: 200, y: y), radius: 80, isSpilled: spilled, floor: 500)
    }

    private func height(_ outline: [CGPoint]) -> CGFloat {
        (outline.map(\.y).max() ?? 0) - (outline.map(\.y).min() ?? 0)
    }

    private func run(_ drop: inout LiquidDrop, _ input: LiquidDrop.Input, seconds: Double) {
        for _ in 0..<Int(seconds * 60) {
            drop.advance(by: 1.0 / 60, input)
        }
    }

    @Test func theFirstFramePlacesItWithoutFalling() {
        var drop = LiquidDrop()
        drop.advance(by: 1, input())

        #expect(drop.center == CGPoint(x: 200, y: 200))
        #expect(drop.agitation == 0)
    }

    @Test func itFollowsTheHeadAndWobblesThenRests() {
        var drop = LiquidDrop()
        drop.advance(by: 0, input())
        run(&drop, input(y: 300), seconds: 0.15)

        #expect(drop.center.y > 200)
        #expect(drop.center.y < 300)
        #expect(drop.agitation > 0.01)

        run(&drop, input(y: 300), seconds: 4)
        #expect(abs(drop.center.y - 300) < 1)
        #expect(drop.agitation < 0.01)
    }

    @Test func itSpillsIntoAPuddleAndGathersBack() {
        var drop = LiquidDrop()
        drop.advance(by: 0, input())
        let upright = height(drop.outline(input()))

        run(&drop, input(spilled: true), seconds: 0.1)
        #expect(!drop.droplets.isEmpty)
        run(&drop, input(spilled: true), seconds: 3)
        #expect(height(drop.outline(input(spilled: true))) < upright / 2)

        run(&drop, input(), seconds: 3)
        #expect(height(drop.outline(input())) > upright * 0.9)
        #expect(drop.droplets.isEmpty)
    }

    @Test func aLongPauseDoesNotBreakTheSprings() {
        var drop = LiquidDrop()
        drop.advance(by: 0, input())
        drop.advance(by: 3600, input(y: 400))

        #expect(drop.outline(input(y: 400)).allSatisfy { abs($0.x - 200) < 200 && abs($0.y - 300) < 300 })
    }

    @Test func liftingTheHeadGathersThePuddleBeforeTheAlertClears() {
        let dropped = InstrumentModel(tilt: 20, limit: 12, field: .alert)
        let lifted = InstrumentModel(tilt: 1, limit: 12, field: .alert)

        #expect(DropMood(dropped) == .spilled)
        #expect(DropMood(lifted) == .worried)
    }

    @Test func aFingerStretchesItAndItSpringsBack() {
        var drop = LiquidDrop()
        drop.advance(by: 0, input())
        var held = input()
        held.touch = CGPoint(x: 270, y: 200)
        run(&drop, held, seconds: 0.1)
        held.touch = CGPoint(x: 380, y: 200)
        run(&drop, held, seconds: 1)

        #expect((drop.outline(held).map(\.x).max() ?? 0) > 340)
        #expect(drop.stretch > 1)

        run(&drop, input(), seconds: 5)
        #expect((drop.outline(input()).map(\.x).max() ?? 0) < 300)
        #expect(drop.stretch == 0)
        #expect(drop.agitation < 0.01)
    }

    @Test func aHopLeavesTheGroundAndLandsAgain() {
        var drop = LiquidDrop()
        drop.advance(by: 0, input())
        drop.hop()
        var highest = drop.center.y
        for _ in 0..<60 {
            drop.advance(by: 1.0 / 60, input())
            highest = min(highest, drop.center.y)
        }

        #expect(highest < 185)
        run(&drop, input(), seconds: 3)
        #expect(abs(drop.center.y - 200) < 1)
    }

    @Test func shakingItHardNeverTearsItApart() {
        var drop = LiquidDrop()
        drop.advance(by: 0, input())
        var shaken = input()
        for frame in 0..<120 {
            shaken.jolt = CGVector(dx: frame / 4 % 2 == 0 ? 3900 : -3900, dy: 2000)
            drop.advance(by: 1.0 / 60, shaken)
        }

        #expect(drop.outline(shaken).allSatisfy { $0.x.isFinite && abs($0.x - 200) < 300 && abs($0.y - 200) < 300 })
        run(&drop, input(), seconds: 6)
        #expect(drop.agitation < 0.01)
    }

    @Test func aPokeShakesItAndItCalmsDown() {
        var drop = LiquidDrop()
        drop.advance(by: 0, input())
        drop.poke(from: 0, strength: 3)
        run(&drop, input(), seconds: 0.1)
        #expect(drop.agitation > 0.02)

        run(&drop, input(), seconds: 5)
        #expect(drop.agitation < 0.01)
    }
}
