// Head motion from a slider, for "try without AirPods" and the simulator.

import Foundation
import Observation

/// Emits `pitch == -demoTilt` at about 25 Hz while running. It needs no headphones
/// and no permission, and its device name says it is a demo.
@MainActor
@Observable
final class SliderMotionSource: DemoMotionSource {
    static let sampleInterval: Duration = .milliseconds(40)

    var demoTilt: Double = 0
    private(set) var isRunning = false

    let isSupported = true
    let authorization = MotionAuthorization.authorized
    var connectedDeviceName: String? { language?.string("Demo") ?? "Demo" }
    var currentTime: TimeInterval { ProcessInfo.processInfo.systemUptime }

    @ObservationIgnored private let language: LanguageStore?
    @ObservationIgnored private let broadcaster = EventBroadcaster<MotionEvent>()
    @ObservationIgnored private var sampling: Task<Void, Never>?

    init(language: LanguageStore? = nil) {
        self.language = language
    }

    func requestAuthorization() async -> MotionAuthorization {
        authorization
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        sampling = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                broadcaster.send(.sample(sample()))
                try? await Task.sleep(for: Self.sampleInterval)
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

    func sample() -> MotionSample {
        MotionSample(timestamp: currentTime, pitch: demoTilt.isFinite ? -demoTilt : 0)
    }
}
