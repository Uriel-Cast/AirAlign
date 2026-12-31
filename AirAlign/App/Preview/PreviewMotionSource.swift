import Foundation
import Observation

/// Emits level or slider-driven samples at 25 Hz while running.
@MainActor
@Observable
final class PreviewMotionSource: DemoMotionSource {
    let isSupported = true
    private(set) var authorization: MotionAuthorization
    private(set) var connectedDeviceName: String?
    private(set) var isRunning = false
    var demoTilt: Double

    var currentTime: TimeInterval { ProcessInfo.processInfo.systemUptime }

    @ObservationIgnored private let broadcaster = EventBroadcaster<MotionEvent>()
    @ObservationIgnored private var sampling: Task<Void, Never>?

    init(
        authorization: MotionAuthorization = .authorized,
        connectedDeviceName: String? = "AirPods Pro",
        demoTilt: Double = 0
    ) {
        self.authorization = authorization
        self.connectedDeviceName = connectedDeviceName
        self.demoTilt = demoTilt
    }

    func requestAuthorization() async -> MotionAuthorization {
        if authorization == .notDetermined {
            authorization = .authorized
            broadcaster.send(.authorizationChanged(authorization))
        }
        return authorization
    }

    func start() {
        guard !isRunning, connectedDeviceName != nil else { return }
        isRunning = true
        sampling = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                broadcaster.send(.sample(MotionSample(timestamp: currentTime, pitch: -demoTilt)))
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
    }

    func stop() {
        sampling?.cancel()
        sampling = nil
        isRunning = false
    }

    func events() -> AsyncStream<MotionEvent> {
        broadcaster.stream()
    }

    /// Lets a preview inject anything, a disconnection for instance.
    func send(_ event: MotionEvent) {
        switch event {
        case .connected(let name): connectedDeviceName = name
        case .disconnected: connectedDeviceName = nil
        case .authorizationChanged(let status): authorization = status
        case .sample, .walking, .call, .interruption: break
        }
        broadcaster.send(event)
    }
}
