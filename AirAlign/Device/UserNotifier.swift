// Local notifications in the app's language.

import Foundation
import UserNotifications

/// The part of `UNUserNotificationCenter` the notifier uses. Replaced in tests.
@MainActor
protocol NotificationCenterClient: AnyObject {
    func permission() async -> NotificationPermission
    func requestPermission() async
    func setCategories(_ categories: Set<UNNotificationCategory>)
    func add(_ request: UNNotificationRequest)
    func removeAll()
}

/// Create it at launch, so that a tap on a notification action is not missed.
@MainActor
final class UserNotifier: NSObject, Notifier {
    nonisolated static let snoozeActionIdentifier = "airalign.action.snooze"
    nonisolated static let postureCategoryIdentifier = "airalign.category.posture"
    nonisolated static let reminderIdentifier = "airalign.notification.posture"
    nonisolated static let pausedIdentifier = "airalign.notification.paused"

    private let language: LanguageStore
    private let center: any NotificationCenterClient
    private let broadcaster = EventBroadcaster<NotifierAction>()
    private var hasListener = false
    /// Actions tapped before anyone listened.
    private var pending: [NotifierAction] = []

    init(language: LanguageStore, center: (any NotificationCenterClient)? = nil) {
        self.language = language
        self.center = center ?? SystemNotificationCenter()
        super.init()
        (self.center as? SystemNotificationCenter)?.setDelegate(self)
        registerCategories()
    }

    func authorization() async -> NotificationPermission {
        await center.permission()
    }

    @discardableResult
    func requestAuthorization() async -> NotificationPermission {
        await center.requestPermission()
        return await center.permission()
    }

    func postPostureReminder() {
        // Again on every post, so the action follows the current language.
        registerCategories()
        let content = content(
            title: language.string("You have been looking down for a while"),
            body: language.string("Lift your gaze")
        )
        content.categoryIdentifier = Self.postureCategoryIdentifier
        center.add(UNNotificationRequest(identifier: Self.reminderIdentifier, content: content, trigger: nil))
    }

    func postPausedInBackground() {
        let content = content(
            title: language.string("AirAlign is paused"),
            body: language.string("Open it to continue.")
        )
        // The short delay lets the app finish leaving the screen.
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.pausedIdentifier, content: content, trigger: trigger))
    }

    func cancelAll() {
        center.removeAll()
    }

    func actions() -> AsyncStream<NotifierAction> {
        let stream = broadcaster.stream()
        hasListener = true
        for action in pending { broadcaster.send(action) }
        pending.removeAll()
        return stream
    }

    func handle(actionIdentifier: String) {
        guard actionIdentifier == Self.snoozeActionIdentifier else { return }
        if hasListener {
            broadcaster.send(.snoozeRequested)
        } else {
            pending.append(.snoozeRequested)
        }
    }

    /// How a notification shows while the app is on screen.
    nonisolated static func presentation(for identifier: String) -> UNNotificationPresentationOptions {
        // The pause notice is only useful away from the app.
        identifier == pausedIdentifier ? [] : [.banner, .list, .sound]
    }

    private func content(title: String, body: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        // The default sound is also what makes the phone vibrate.
        content.sound = .default
        return content
    }

    private func registerCategories() {
        let snooze = UNNotificationAction(
            identifier: Self.snoozeActionIdentifier,
            title: language.string("Snooze 15 min")
        )
        center.setCategories([
            UNNotificationCategory(
                identifier: Self.postureCategoryIdentifier,
                actions: [snooze],
                intentIdentifiers: []
            )
        ])
    }
}

extension UserNotifier: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler(Self.presentation(for: notification.request.identifier))
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let action = response.actionIdentifier
        Task { @MainActor [weak self] in self?.handle(actionIdentifier: action) }
        completionHandler()
    }
}

final class SystemNotificationCenter: NotificationCenterClient {
    private let center = UNUserNotificationCenter.current()

    func setDelegate(_ delegate: any UNUserNotificationCenterDelegate) {
        center.delegate = delegate
    }

    func permission() async -> NotificationPermission {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        case .authorized, .provisional, .ephemeral: .authorized
        @unknown default: .denied
        }
    }

    func requestPermission() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    func setCategories(_ categories: Set<UNNotificationCategory>) {
        center.setNotificationCategories(categories)
    }

    func add(_ request: UNNotificationRequest) {
        center.add(request)
    }

    func removeAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
}
