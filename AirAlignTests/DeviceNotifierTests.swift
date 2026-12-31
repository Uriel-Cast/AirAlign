import Foundation
import Testing
import UserNotifications
@testable import AirAlign

private final class FakeNotificationCenter: NotificationCenterClient {
    var status = NotificationPermission.notDetermined
    private(set) var categories: Set<UNNotificationCategory> = []
    private(set) var requests: [UNNotificationRequest] = []
    private(set) var removals = 0

    func permission() async -> NotificationPermission { status }
    func requestPermission() async { status = .authorized }
    func setCategories(_ categories: Set<UNNotificationCategory>) { self.categories = categories }
    func add(_ request: UNNotificationRequest) { requests.append(request) }
    func removeAll() { removals += 1 }
}

struct DeviceNotifierTests {
    private let center = FakeNotificationCenter()

    private func makeLanguage(_ language: AppLanguage = .en) -> LanguageStore {
        let defaults = UserDefaults(suiteName: "DeviceNotifierTests.\(UUID().uuidString)")!
        let store = LanguageStore(defaults: defaults)
        store.language = language
        return store
    }

    @Test func reminderCarriesTheSnoozeAction() throws {
        let language = makeLanguage()
        let notifier = UserNotifier(language: language, center: center)

        notifier.postPostureReminder()

        let request = try #require(center.requests.first)
        #expect(request.content.title == language.string("You have been looking down for a while"))
        #expect(request.content.categoryIdentifier == UserNotifier.postureCategoryIdentifier)
        #expect(request.trigger == nil)
        let action = try #require(center.categories.first?.actions.first)
        #expect(action.identifier == UserNotifier.snoozeActionIdentifier)
        #expect(action.title == language.string("Snooze 15 min"))
    }

    @Test func pauseNoticeReplacesItself() {
        let notifier = UserNotifier(language: makeLanguage(), center: center)

        notifier.postPausedInBackground()
        notifier.postPausedInBackground()

        #expect(center.requests.map(\.identifier) == Array(repeating: UserNotifier.pausedIdentifier, count: 2))
        #expect(center.requests.first?.content.categoryIdentifier == "")
    }

    @Test func textFollowsTheChosenLanguage() {
        let language = makeLanguage(.es)
        let notifier = UserNotifier(language: language, center: center)

        notifier.postPausedInBackground()

        #expect(center.requests.first?.content.title == language.string("AirAlign is paused"))
    }

    @Test func permissionAndCancel() async {
        let notifier = UserNotifier(language: makeLanguage(), center: center)

        #expect(await notifier.authorization() == .notDetermined)
        #expect(await notifier.requestAuthorization() == .authorized)
        notifier.cancelAll()
        #expect(center.removals == 1)
    }

    @Test func snoozeReachesListenersEvenIfTappedEarly() async {
        let notifier = UserNotifier(language: makeLanguage(), center: center)
        notifier.handle(actionIdentifier: UNNotificationDefaultActionIdentifier)
        notifier.handle(actionIdentifier: UserNotifier.snoozeActionIdentifier)

        for await action in notifier.actions() {
            #expect(action == .snoozeRequested)
            break
        }
    }

    @Test func onlyTheReminderShowsOnScreen() {
        #expect(UserNotifier.presentation(for: UserNotifier.pausedIdentifier).isEmpty)
        #expect(UserNotifier.presentation(for: UserNotifier.reminderIdentifier).contains(.banner))
    }
}
