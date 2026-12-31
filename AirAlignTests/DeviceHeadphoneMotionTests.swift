import Foundation
import Testing
@testable import AirAlign

private final class FakeHeadphoneHardware: HeadphoneHardware {
    var isMotionAvailable = true
    var authorization = MotionAuthorization.authorized
    var outputDeviceName: String? = "AirPods Pro"
    /// Applied by `startSampling`, like the user answering the prompt.
    var promptAnswer: MotionAuthorization?
    private(set) var isSampling = false
    private(set) var startCount = 0
    private var handler: ((HeadphoneSignal) -> Void)?

    func observe(_ handler: @escaping (HeadphoneSignal) -> Void) { self.handler = handler }

    func startSampling() {
        isSampling = true
        startCount += 1
        if let promptAnswer { authorization = promptAnswer }
    }

    func stopSampling() { isSampling = false }
    func send(_ signal: HeadphoneSignal) { handler?(signal) }
}

private func sample(_ timestamp: TimeInterval, pitch: Double = -5) -> MotionSample {
    MotionSample(timestamp: timestamp, pitch: pitch)
}

struct DeviceHeadphoneStateTests {
    private func apply(
        _ signal: HeadphoneSignal, to state: inout HeadphoneMotionState, at now: TimeInterval = 10
    ) -> [MotionEvent] {
        state.apply(signal, at: now, deviceName: "AirPods")
    }

    @Test func startsWithoutADevice() {
        #expect(!HeadphoneMotionState().isConnected)
    }

    @Test func connectionIsReportedOnce() {
        var state = HeadphoneMotionState()

        #expect(apply(.connection(true), to: &state) == [.connected(deviceName: "AirPods")])
        #expect(apply(.connection(true), to: &state).isEmpty)
        #expect(apply(.connection(false), to: &state) == [.disconnected])
        #expect(apply(.connection(false), to: &state).isEmpty)
    }

    @Test func samplesAreForwardedOnlyWhileSampling() {
        var state = HeadphoneMotionState()
        _ = apply(.connection(true), to: &state)

        #expect(apply(.sample(sample(10)), to: &state).isEmpty)
        _ = state.startSampling()
        #expect(apply(.sample(sample(11)), to: &state) == [.sample(sample(11))])
        _ = state.stopSampling()
        #expect(apply(.sample(sample(12)), to: &state).isEmpty)
    }

    @Test func dataProvesAConnectionNobodyAnnounced() {
        var state = HeadphoneMotionState()
        _ = state.startSampling()

        #expect(apply(.sample(sample(1)), to: &state) == [.connected(deviceName: "AirPods"), .sample(sample(1))])
    }

    @Test func samplesMeasuredBeforeADisconnectionAreDropped() {
        var state = HeadphoneMotionState()
        _ = state.startSampling()
        _ = apply(.connection(true), to: &state)
        _ = apply(.connection(false), to: &state, at: 20)

        #expect(apply(.sample(sample(19.9)), to: &state).isEmpty)
        #expect(!state.isConnected)
        #expect(apply(.sample(sample(21)), to: &state).first == .connected(deviceName: "AirPods"))
    }

    @Test func brokenReadingsAreNotData() {
        var state = HeadphoneMotionState()
        _ = state.startSampling()

        #expect(apply(.sample(sample(1, pitch: .nan)), to: &state).isEmpty)
        #expect(!state.isConnected)
    }

    @Test func walkingChangesOnClearAnswersOnly() {
        var state = HeadphoneMotionState()
        _ = state.startSampling()

        #expect(apply(.activity(isMoving: true, isStill: false), to: &state) == [.walking(true)])
        #expect(apply(.activity(isMoving: true, isStill: false), to: &state).isEmpty)
        #expect(apply(.activity(isMoving: false, isStill: false), to: &state).isEmpty)
        #expect(apply(.activity(isMoving: false, isStill: true), to: &state) == [.walking(false)])
    }

    @Test func disconnectingEndsTheWalkAfterTheDisconnection() {
        var state = HeadphoneMotionState()
        _ = state.startSampling()
        _ = apply(.connection(true), to: &state)
        _ = apply(.activity(isMoving: true, isStill: false), to: &state)

        #expect(apply(.connection(false), to: &state) == [.disconnected, .walking(false)])
    }

    @Test func stoppingEndsTheWalk() {
        var state = HeadphoneMotionState()
        _ = state.startSampling()
        _ = apply(.activity(isMoving: true, isStill: false), to: &state)

        #expect(state.stopSampling() == [.walking(false)])
    }

    @Test func callsAreReportedEvenWhenIdleAndRepeatedOnStart() {
        var state = HeadphoneMotionState()

        #expect(apply(.calls(active: true), to: &state) == [.call(true)])
        #expect(apply(.calls(active: true), to: &state).isEmpty)
        #expect(state.startSampling() == [.call(true)])
        #expect(apply(.calls(active: false), to: &state) == [.call(false)])
    }

    @Test func comingBackEndsAnInterruptionTheSystemForgot() {
        var state = HeadphoneMotionState()

        #expect(apply(.appBecameActive, to: &state).isEmpty)
        #expect(apply(.interruption(began: true), to: &state) == [.interruption(true)])
        #expect(apply(.appBecameActive, to: &state) == [.interruption(false)])
        #expect(apply(.interruption(began: false), to: &state).isEmpty)
    }

    @Test func authorizationIsReportedOnChange() {
        var state = HeadphoneMotionState(authorization: .notDetermined)

        #expect(apply(.authorization(.notDetermined), to: &state).isEmpty)
        #expect(apply(.authorization(.denied), to: &state) == [.authorizationChanged(.denied)])
    }
}

struct DeviceHeadphoneSourceTests {
    private func makeSource(_ hardware: FakeHeadphoneHardware) -> HeadphoneMotionSource {
        HeadphoneMotionSource(
            hardware: hardware,
            clock: { 100 },
            promptTimeout: .milliseconds(100),
            promptPollInterval: .milliseconds(5)
        )
    }

    private func first(_ count: Int, of stream: AsyncStream<MotionEvent>) async -> [MotionEvent] {
        var events: [MotionEvent] = []
        for await event in stream {
            events.append(event)
            if events.count == count { break }
        }
        return events
    }

    private func waitForStarts(_ count: Int, of hardware: FakeHeadphoneHardware) async {
        for _ in 0..<500 where hardware.startCount < count {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func asksAgainWhileNoDataArrives() async {
        let hardware = FakeHeadphoneHardware()
        let source = HeadphoneMotionSource(hardware: hardware, restartInterval: .milliseconds(20))
        source.start()

        await waitForStarts(3, of: hardware)

        #expect(hardware.startCount >= 3)
        #expect(hardware.isSampling)
        source.stop()
    }

    @Test func stopsAskingOnceDataArrivesOrTheSourceStops() async throws {
        let hardware = FakeHeadphoneHardware()
        let source = HeadphoneMotionSource(hardware: hardware, restartInterval: .milliseconds(20))
        source.start()
        hardware.send(.sample(sample(1)))
        let afterData = hardware.startCount

        try await Task.sleep(for: .milliseconds(120))
        #expect(hardware.startCount == afterData)

        source.stop()
        hardware.send(.connection(false))
        try await Task.sleep(for: .milliseconds(120))
        #expect(hardware.startCount == afterData)
        #expect(!hardware.isSampling)
    }

    @Test func aConnectionRestartsTheUpdates() {
        let hardware = FakeHeadphoneHardware()
        let source = HeadphoneMotionSource(hardware: hardware, restartInterval: .seconds(60))
        source.start()

        hardware.send(.connection(true))

        #expect(hardware.startCount == 2)
        source.stop()
    }

    @Test func reportsNoDeviceUntilTheSystemDoes() {
        let hardware = FakeHeadphoneHardware()
        let source = makeSource(hardware)
        source.start()

        #expect(source.isRunning)
        #expect(source.connectedDeviceName == nil)

        hardware.send(.connection(true))
        #expect(source.connectedDeviceName == "AirPods Pro")

        hardware.send(.connection(false))
        #expect(source.connectedDeviceName == nil)
    }

    @Test func usesAGenericNameAndFollowsTheRoute() {
        let hardware = FakeHeadphoneHardware()
        hardware.outputDeviceName = nil
        let source = makeSource(hardware)

        hardware.send(.connection(true))
        #expect(source.connectedDeviceName == "Headphones")

        hardware.outputDeviceName = "AirPods Max"
        hardware.send(.routeChanged)
        #expect(source.connectedDeviceName == "AirPods Max")
    }

    @Test func everyStreamReceivesTheEvents() async {
        let hardware = FakeHeadphoneHardware()
        let source = makeSource(hardware)
        let one = source.events()
        let two = source.events()

        source.start()
        hardware.send(.sample(sample(100)))
        source.stop()

        let expected: [MotionEvent] = [.connected(deviceName: "AirPods Pro"), .sample(sample(100))]
        #expect(await first(2, of: one) == expected)
        #expect(await first(2, of: two) == expected)
        #expect(!hardware.isSampling)
    }

    @Test(arguments: [MotionAuthorization.denied, .restricted])
    func doesNotSampleWithoutPermission(status: MotionAuthorization) {
        let hardware = FakeHeadphoneHardware()
        hardware.authorization = status
        let source = makeSource(hardware)

        source.start()

        #expect(!source.isRunning)
        #expect(!hardware.isSampling)
    }

    @Test func doesNotRunWhereUnsupported() async {
        let hardware = FakeHeadphoneHardware()
        hardware.isMotionAvailable = false
        hardware.authorization = .notDetermined
        let source = makeSource(hardware)

        source.start()

        #expect(!source.isSupported)
        #expect(!source.isRunning)
        #expect(await source.requestAuthorization() == .notDetermined)
    }

    @Test func requestingPermissionSamplesOnlyUntilAnswered() async {
        let hardware = FakeHeadphoneHardware()
        hardware.authorization = .notDetermined
        hardware.promptAnswer = .authorized
        let source = makeSource(hardware)

        #expect(await source.requestAuthorization() == .authorized)
        #expect(source.authorization == .authorized)
        #expect(!hardware.isSampling)
    }

    @Test func anUnansweredPromptTimesOut() async {
        let hardware = FakeHeadphoneHardware()
        hardware.authorization = .notDetermined
        let source = makeSource(hardware)

        #expect(await source.requestAuthorization() == .notDetermined)
        #expect(!hardware.isSampling)
    }

    /// The simulator has no headphone motion, so the real hardware layer must stay empty handed.
    @Test func theSimulatorNeverShowsADevice() {
        let source = HeadphoneMotionSource()
        source.start()

        #expect(source.connectedDeviceName == nil)
        source.stop()
    }
}

struct DeviceSliderMotionTests {
    @Test func emitsTheOppositeOfTheTilt() async {
        let source = SliderMotionSource()
        source.demoTilt = 19
        let stream = source.events()
        source.start()
        defer { source.stop() }

        for await event in stream {
            guard case .sample(let sample) = event else { continue }
            #expect(sample.pitch == -19)
            break
        }
    }

    @Test func isLabelledAsADemoAndStops() {
        let source = SliderMotionSource()

        #expect(source.connectedDeviceName == "Demo")
        source.start()
        source.start()
        #expect(source.isRunning)
        source.stop()
        #expect(!source.isRunning)
    }
}
