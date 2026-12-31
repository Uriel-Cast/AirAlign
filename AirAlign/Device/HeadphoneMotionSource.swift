// Head motion from real headphones.

import Foundation
import Observation

/// Create one for the whole app. It reports a device only after the system
/// reported a connection or delivered data, and forwards samples only while running.
///
/// Calls are reported at any time. Audio interruptions only arrive while the app's
/// audio session is active. Walking is reported only while running.
@MainActor
@Observable
final class HeadphoneMotionSource: MotionSource {
    private(set) var authorization: MotionAuthorization
    private(set) var connectedDeviceName: String?
    private(set) var isRunning = false

    var isSupported: Bool { hardware.isMotionAvailable }
    var currentTime: TimeInterval { clock() }

    @ObservationIgnored private let hardware: any HeadphoneHardware
    @ObservationIgnored private let language: LanguageStore?
    @ObservationIgnored private let clock: () -> TimeInterval
    @ObservationIgnored private let promptTimeout: Duration
    @ObservationIgnored private let promptPollInterval: Duration
    @ObservationIgnored private let broadcaster = EventBroadcaster<MotionEvent>()
    @ObservationIgnored private var state: HeadphoneMotionState
    @ObservationIgnored private var authorizationRequest: Task<MotionAuthorization, Never>?

    /// - Parameters:
    ///   - language: localizes the name used when the system reports none.
    ///   - hardware: replaced in tests.
    init(
        language: LanguageStore? = nil,
        hardware: (any HeadphoneHardware)? = nil,
        clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        promptTimeout: Duration = .seconds(60),
        promptPollInterval: Duration = .milliseconds(200)
    ) {
        let hardware = hardware ?? SystemHeadphoneHardware()
        self.hardware = hardware
        self.language = language
        self.clock = clock
        self.promptTimeout = promptTimeout
        self.promptPollInterval = promptPollInterval
        authorization = hardware.authorization
        state = HeadphoneMotionState(authorization: hardware.authorization)
        hardware.observe { [weak self] in self?.receive($0) }
    }

    /// Returns the current status if the system never answers within the timeout.
    func requestAuthorization() async -> MotionAuthorization {
        receive(.authorization(hardware.authorization))
        guard isSupported, authorization == .notDetermined else { return authorization }
        if let authorizationRequest { return await authorizationRequest.value }

        let request = Task { [weak self] () -> MotionAuthorization in
            guard let self else { return .notDetermined }
            // There is no request API: asking for data is what shows the prompt.
            hardware.startSampling()
            let deadline = ContinuousClock.now + promptTimeout
            while hardware.authorization == .notDetermined, ContinuousClock.now < deadline {
                try? await Task.sleep(for: promptPollInterval)
            }
            if !isRunning { hardware.stopSampling() }
            receive(.authorization(hardware.authorization))
            authorizationRequest = nil
            return authorization
        }
        authorizationRequest = request
        return await request.value
    }

    func start() {
        receive(.authorization(hardware.authorization))
        guard !isRunning, isSupported, authorization != .denied, authorization != .restricted else { return }
        isRunning = true
        publish(state.startSampling())
        hardware.startSampling()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        hardware.stopSampling()
        publish(state.stopSampling())
    }

    func events() -> AsyncStream<MotionEvent> {
        broadcaster.stream()
    }

    private func receive(_ signal: HeadphoneSignal) {
        publish(state.apply(signal, at: currentTime, deviceName: deviceName))
        if signal == .routeChanged { updateDeviceName() }
    }

    private var deviceName: String {
        hardware.outputDeviceName ?? language?.string("Headphones") ?? "Headphones"
    }

    private func publish(_ events: [MotionEvent]) {
        for event in events {
            switch event {
            case .connected, .disconnected:
                updateDeviceName()
            case .authorizationChanged(let status):
                authorization = status
            case .sample, .walking, .call, .interruption:
                break
            }
            broadcaster.send(event)
        }
    }

    /// Assigns only on change, so observers are not redrawn for every sample.
    private func updateDeviceName() {
        let name = state.isConnected ? deviceName : nil
        if name != connectedDeviceName { connectedDeviceName = name }
    }
}
