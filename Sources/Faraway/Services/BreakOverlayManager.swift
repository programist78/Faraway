import AppKit
import SwiftUI

private final class BreakOverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class BreakOverlayManager {
    private var windows: [NSWindow] = []
    private weak var model: AppModel?
    private weak var previousApplication: NSRunningApplication?
    private var screenObserver: NSObjectProtocol?
    private var foregroundTask: Task<Void, Never>?
    private var attentionRequestID: Int?

    init() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.rebuildForCurrentScreens() }
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    func show(model: AppModel) {
        self.model = model
        if previousApplication == nil {
            previousApplication = NSWorkspace.shared.frontmostApplication
        }
        buildWindows(model: model)
        scheduleForegroundReinforcement()
    }

    func hide(restoreFocus: Bool = false) {
        foregroundTask?.cancel()
        foregroundTask = nil
        if let attentionRequestID {
            NSApp.cancelUserAttentionRequest(attentionRequestID)
            self.attentionRequestID = nil
        }
        windows.forEach { $0.orderOut(nil); $0.close() }
        windows.removeAll()
        model = nil

        if restoreFocus, let previousApplication,
           previousApplication.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApplication.activate(options: [])
        }
        previousApplication = nil
    }

    private func rebuildForCurrentScreens() {
        guard let model, model.mode == .breakScreen || model.mode == .completed else { return }
        buildWindows(model: model)
    }

    private func buildWindows(model: AppModel) {
        windows.forEach { $0.orderOut(nil); $0.close() }
        windows.removeAll()

        let screens = NSScreen.screens
        for (index, screen) in screens.enumerated() {
            let window = BreakOverlayPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .transient, .ignoresCycle]
            window.isFloatingPanel = true
            window.becomesKeyOnlyIfNeeded = false
            window.worksWhenModal = true
            window.backgroundColor = .clear
            window.isOpaque = true
            window.hasShadow = false
            window.hidesOnDeactivate = false
            window.canHide = false
            window.isReleasedWhenClosed = false
            window.animationBehavior = .none
            window.isMovable = false
            window.isMovableByWindowBackground = false
            window.contentView = NSHostingView(rootView: BreakOverlayView(model: model, isPrimary: index == 0))
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            windows.append(window)
        }

        forceOverlayToForeground()
    }

    private func scheduleForegroundReinforcement() {
        foregroundTask?.cancel()
        foregroundTask = Task { [weak self] in
            for delayMilliseconds in [120, 350, 700] {
                try? await Task.sleep(nanoseconds: UInt64(delayMilliseconds) * 1_000_000)
                guard !Task.isCancelled, let self,
                      self.model?.mode == .breakScreen || self.model?.mode == .completed else { return }
                self.forceOverlayToForeground()
            }

            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self,
                      self.model?.mode == .breakScreen || self.model?.mode == .completed else { return }
                self.keepOverlayVisible()
            }
        }
    }

    private func forceOverlayToForeground() {
        guard let primaryWindow = windows.first else { return }

        let currentApplication = NSRunningApplication.current
        if let previousApplication,
           previousApplication.bundleIdentifier != currentApplication.bundleIdentifier {
            currentApplication.activate(from: previousApplication, options: [.activateAllWindows])
        }

        NSApp.unhide(nil)
        NSApp.activate()
        currentApplication.activate(options: [.activateAllWindows])

        keepOverlayVisible()
        primaryWindow.makeKey()

        if !NSApp.isActive, attentionRequestID == nil {
            attentionRequestID = NSApp.requestUserAttention(.criticalRequest)
        }
    }

    private func keepOverlayVisible() {
        windows.forEach { window in
            window.orderFrontRegardless()
            if let screen = window.screen {
                window.setFrame(screen.frame, display: true)
            }
        }
    }
}
