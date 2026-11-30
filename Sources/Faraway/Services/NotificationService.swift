import AppKit
import Foundation
import UserNotifications

enum BreakNotificationCopy {
    static let title = "Time for an eye break"

    static func body(durationSeconds: Int) -> String {
        "A \(durationSeconds)-second break is starting now. Look into the distance and relax your shoulders."
    }
}

@MainActor
final class NotificationService: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published private(set) var authorizationText = "Not requested"
    @Published private(set) var lastDeliveryText = "No notification sent yet"

    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, error in
            Task { @MainActor in
                if let error {
                    self?.authorizationText = "Unavailable: \(error.localizedDescription)"
                } else {
                    self?.authorizationText = granted ? "Allowed" : "Not allowed"
                }
            }
        }
    }

    func ensureAuthorization() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            Task { @MainActor in
                guard let self else { return }
                self.updateAuthorizationText(for: settings.authorizationStatus)
                if settings.authorizationStatus == .notDetermined {
                    self.requestAuthorization()
                }
            }
        }
    }

    func refreshAuthorization() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            Task { @MainActor in
                self?.updateAuthorizationText(for: settings.authorizationStatus)
            }
        }
    }

    func sendCameraUnavailableNotice() {
        let content = UNMutableNotificationContent()
        content.title = "Camera status unavailable"
        content.body = "Faraway will try again in one minute and will not block your screen."
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        submit(request)
    }

    func sendBreakStartingNotice(durationSeconds: Int, soundEnabled: Bool) {
        let content = UNMutableNotificationContent()
        content.title = BreakNotificationCopy.title
        content.body = BreakNotificationCopy.body(durationSeconds: durationSeconds)
        content.sound = soundEnabled ? .default : nil
        let request = UNNotificationRequest(
            identifier: "break-start-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        submit(request)
    }

    func sendTestNotice(soundEnabled: Bool) {
        let content = UNMutableNotificationContent()
        content.title = "Faraway notifications are working"
        content.body = "You’ll receive a system notification when an eye break starts."
        content.sound = soundEnabled ? .default : nil
        let request = UNNotificationRequest(
            identifier: "notification-test-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        submit(request)
    }

    func openSystemNotificationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func playBreakStartSound() {
        playSound(named: "Submarine", volume: 0.14)
    }

    func playBreakCompleteSound() {
        playSound(named: "Pop", volume: 0.16)
    }

    private func playSound(named name: String, volume: Float) {
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.volume = volume
        sound.play()
    }

    private func updateAuthorizationText(for status: UNAuthorizationStatus) {
        switch status {
        case .authorized, .provisional, .ephemeral:
            authorizationText = "Allowed"
        case .denied:
            authorizationText = "Not allowed"
        case .notDetermined:
            authorizationText = "Not requested"
        @unknown default:
            authorizationText = "Unavailable"
        }
    }

    private func submit(_ request: UNNotificationRequest) {
        UNUserNotificationCenter.current().add(request) { [weak self] error in
            Task { @MainActor in
                if let error {
                    let nsError = error as NSError
                    self?.lastDeliveryText = "Failed: \(error.localizedDescription)"
                    if nsError.domain == UNErrorDomain && nsError.code == 1 {
                        self?.authorizationText = "Not allowed"
                    }
                } else {
                    self?.lastDeliveryText = "Delivered to Notification Center"
                }
            }
        }
    }
}
