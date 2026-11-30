import AppKit
import CoreGraphics
import Foundation

enum SystemActivitySignal {
    static let anyInputEventType = CGEventType(rawValue: UInt32.max)!
}

@MainActor
final class ActivityService: ObservableObject {
    @Published private(set) var isSleeping = false
    @Published private(set) var isSessionLocked = false

    private var observers: [NSObjectProtocol] = []

    init() {
        let center = NSWorkspace.shared.notificationCenter
        observe(center, name: NSWorkspace.willSleepNotification) { [weak self] in
            self?.isSleeping = true
        }
        observe(center, name: NSWorkspace.didWakeNotification) { [weak self] in
            self?.isSleeping = false
        }
        observe(center, name: NSWorkspace.screensDidSleepNotification) { [weak self] in
            self?.isSleeping = true
        }
        observe(center, name: NSWorkspace.screensDidWakeNotification) { [weak self] in
            self?.isSleeping = false
        }
        observe(center, name: NSWorkspace.sessionDidResignActiveNotification) { [weak self] in
            self?.isSessionLocked = true
        }
        observe(center, name: NSWorkspace.sessionDidBecomeActiveNotification) { [weak self] in
            self?.isSessionLocked = false
        }
    }

    var isPausedBySystem: Bool { isSleeping || isSessionLocked }

    var idleSeconds: TimeInterval {
        let value = CGEventSource.secondsSinceLastEventType(
            .hidSystemState,
            eventType: SystemActivitySignal.anyInputEventType
        )
        return value.isFinite ? max(0, value) : 0
    }

    private func observe(
        _ center: NotificationCenter,
        name: Notification.Name,
        action: @escaping @MainActor () -> Void
    ) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            Task { @MainActor in action() }
        }
        observers.append(token)
    }

    deinit {
        let center = NSWorkspace.shared.notificationCenter
        observers.forEach(center.removeObserver)
    }
}
