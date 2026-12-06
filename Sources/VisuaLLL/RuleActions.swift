import Foundation
import AppKit
import UserNotifications
import LLLCore
import LLLClient

/// Performs a rule action: notification (when the app is bundled), sound, Dock attention.
/// Notifications need a bundled app; under `swift run` they are skipped silently.
@MainActor
enum RuleActions {
    private static var authRequested = false

    /// Requests notification authorization once, the first time a notifying rule turns on.
    static func requestAuthorizationIfNeeded() {
        guard !authRequested else { return }
        authRequested = true
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    static func perform(_ actions: [RuleAction]) {
        for action in actions {
            if action.bounce {
                NSApp.requestUserAttention(.informationalRequest)
            }
            if action.sound {
                NSSound(named: "Glass")?.play()
            }
            if action.notify {
                post(action)
            }
        }
    }

    private static func post(_ action: RuleAction) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized else { return }
            let content = UNMutableNotificationContent()
            content.title = action.title
            content.body = action.body
            let request = UNNotificationRequest(identifier: UUID().uuidString,
                                                content: content,
                                                trigger: nil)
            center.add(request) { _ in }
        }
    }
}
