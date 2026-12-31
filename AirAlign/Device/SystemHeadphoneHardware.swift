// The thin layer over CoreMotion, CallKit and AVFAudio. It only forwards signals.

import AVFAudio
import CallKit
import CoreMotion
import Foundation
import UIKit

/// What `HeadphoneMotionSource` needs from the device.
@MainActor
protocol HeadphoneHardware: AnyObject {
    var isMotionAvailable: Bool { get }
    var authorization: MotionAuthorization { get }
    /// Name of the Bluetooth audio output, if any. Only used as a label.
    var outputDeviceName: String? { get }
    /// Starts reporting connection, calls, interruptions and activation. Call once.
    func observe(_ handler: @escaping (HeadphoneSignal) -> Void)
    /// Starts motion and activity updates. Shows the permission prompt when needed.
    func startSampling()
    func stopSampling()
}

/// Core Motion delivers on the queue it is given (the main queue here), and the
/// delegate on that same queue. The hop only matters if that ever changes.
private nonisolated func onMain(_ body: @escaping @MainActor @Sendable () -> Void) {
    if Thread.isMainThread {
        MainActor.assumeIsolated(body)
    } else {
        DispatchQueue.main.async(execute: body)
    }
}

final class SystemHeadphoneHardware: NSObject, HeadphoneHardware {
    private let motionManager = CMHeadphoneMotionManager()
    private let activityManager = CMHeadphoneActivityManager()
    private let callObserver = CXCallObserver()
    private var observers: [any NSObjectProtocol] = []
    private var handler: ((HeadphoneSignal) -> Void)?

    var isMotionAvailable: Bool { motionManager.isDeviceMotionAvailable }

    var authorization: MotionAuthorization {
        switch CMHeadphoneMotionManager.authorizationStatus() {
        case .notDetermined: .notDetermined
        case .authorized: .authorized
        case .denied: .denied
        case .restricted: .restricted
        @unknown default: .restricted
        }
    }

    var outputDeviceName: String? {
        let bluetooth: [AVAudioSession.Port] = [.bluetoothA2DP, .bluetoothHFP, .bluetoothLE]
        return AVAudioSession.sharedInstance().currentRoute.outputs
            .first { bluetooth.contains($0.portType) }?
            .portName
    }

    func observe(_ handler: @escaping (HeadphoneSignal) -> Void) {
        guard self.handler == nil else { return }
        self.handler = handler

        motionManager.delegate = self
        motionManager.startConnectionStatusUpdates()

        callObserver.setDelegate(self, queue: .main)
        reportCalls()

        let center = NotificationCenter.default
        observers = [
            center.addObserver(
                forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
            ) { @Sendable [weak self] notification in
                let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                let reason = notification.userInfo?[AVAudioSessionInterruptionReasonKey] as? UInt
                onMain { [weak self] in self?.reportInterruption(type: type, reason: reason) }
            },
            center.addObserver(
                forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
            ) { @Sendable [weak self] _ in
                onMain { [weak self] in self?.send(.routeChanged) }
            },
            center.addObserver(
                forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { @Sendable [weak self] _ in
                onMain { [weak self] in self?.reportActivation() }
            },
        ]
    }

    func startSampling() {
        if motionManager.isDeviceMotionAvailable, !motionManager.isDeviceMotionActive {
            motionManager.startDeviceMotionUpdates(to: .main) { @Sendable [weak self] motion, error in
                let sample = motion.map { motion in
                    let degrees = 180 / Double.pi
                    return MotionSample(
                        timestamp: motion.timestamp,
                        pitch: motion.attitude.pitch * degrees,
                        roll: motion.attitude.roll * degrees,
                        yaw: motion.attitude.yaw * degrees
                    )
                }
                let failed = error != nil
                onMain { [weak self] in self?.receive(sample, failed: failed) }
            }
        }
        if activityManager.isActivityAvailable, !activityManager.isActivityActive {
            activityManager.startActivityUpdates(to: .main) { @Sendable [weak self] activity, _ in
                guard let activity else { return }
                let isMoving = activity.walking || activity.running
                let isStill = activity.stationary
                onMain { [weak self] in self?.send(.activity(isMoving: isMoving, isStill: isStill)) }
            }
        }
    }

    func stopSampling() {
        motionManager.stopDeviceMotionUpdates()
        activityManager.stopActivityUpdates()
    }

    private func send(_ signal: HeadphoneSignal) {
        handler?(signal)
    }

    private func receive(_ sample: MotionSample?, failed: Bool) {
        if failed {
            send(.authorization(authorization))
        } else if let sample {
            send(.sample(sample))
        }
    }

    private func reportCalls() {
        send(.calls(active: callObserver.calls.contains { !$0.hasEnded }))
    }

    private func reportActivation() {
        send(.authorization(authorization))
        reportCalls()
        send(.appBecameActive)
    }

    private func reportInterruption(type: UInt?, reason: UInt?) {
        guard let type = type.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) else { return }
        // Removing the headphones is reported by the motion delegate, and this
        // kind of interruption may never end.
        let reason = reason.flatMap(AVAudioSession.InterruptionReason.init(rawValue:))
        if type == .began, reason == .routeDisconnected || reason == .builtInMicMuted { return }
        send(.interruption(began: type == .began))
    }
}

extension SystemHeadphoneHardware: CMHeadphoneMotionManagerDelegate {
    nonisolated func headphoneMotionManagerDidConnect(_ manager: CMHeadphoneMotionManager) {
        onMain { [weak self] in self?.send(.connection(true)) }
    }

    nonisolated func headphoneMotionManagerDidDisconnect(_ manager: CMHeadphoneMotionManager) {
        onMain { [weak self] in self?.send(.connection(false)) }
    }
}

extension SystemHeadphoneHardware: CXCallObserverDelegate {
    nonisolated func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) {
        onMain { [weak self] in self?.reportCalls() }
    }
}
