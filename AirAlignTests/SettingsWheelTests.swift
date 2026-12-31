import Foundation
import Testing
@testable import AirAlign

struct SettingsWheelTests {
    private let notch = SettingsWheelLogic.pointsPerNotch

    @Test func draggingRightWaitsLonger() {
        #expect(SettingsWheelLogic.value(from: 30, translation: notch) == 35)
        #expect(SettingsWheelLogic.value(from: 30, translation: -2 * notch) == 20)
        #expect(SettingsWheelLogic.value(from: 30, translation: notch * 0.4) == 30)
        #expect(SettingsWheelLogic.value(from: 30, translation: notch * 0.6) == 35)
    }

    @Test func stopsAtBothEnds() {
        #expect(SettingsWheelLogic.value(from: 30, translation: 1000) == 90)
        #expect(SettingsWheelLogic.value(from: 30, translation: -1000) == 10)
        #expect(SettingsWheelLogic.value(from: 90, notches: 1) == 90)
        #expect(SettingsWheelLogic.value(from: 10, notches: -1) == 10)
    }

    @Test(arguments: [(32, 30), (33, 35), (0, 10), (200, 90), (45, 45)])
    func snapsToANotch(stored: Int, expected: Int) {
        #expect(SettingsWheelLogic.snapped(stored) == expected)
    }

    @Test func residualKeepsTheRidgesUnderTheFinger() {
        #expect(SettingsWheelLogic.residual(from: 30, translation: notch + 4) == 4)
        #expect(SettingsWheelLogic.residual(from: 30, translation: notch - 4) == -4)
    }

    @Test func theEndsResist() {
        let pushed = SettingsWheelLogic.residual(from: 90, translation: 200)
        let other = SettingsWheelLogic.residual(from: 10, translation: -200)

        #expect(pushed > 0 && pushed <= notch / 2)
        #expect(other < 0 && other >= -notch / 2)
    }

    @Test func onlyAFlickKeepsTurning() {
        #expect(SettingsWheelLogic.momentumNotches(velocity: 100) == 0)
        #expect(SettingsWheelLogic.momentumNotches(velocity: 540) == 3)
        #expect(SettingsWheelLogic.momentumNotches(velocity: -540) == -3)
        #expect(SettingsWheelLogic.momentumNotches(velocity: 9000) == SettingsWheelLogic.maximumMomentum)
        #expect(SettingsWheelLogic.momentumNotches(velocity: .nan) == 0)
    }

    @Test func momentumSlowsDown() {
        let delays = SettingsWheelLogic.momentumDelays(count: 6)

        #expect(delays.count == 6)
        #expect(delays == delays.sorted())
        #expect(delays.first! < delays.last!)
        #expect(SettingsWheelLogic.momentumDelays(count: 0).isEmpty)
    }
}
