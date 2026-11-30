import AppKit
import SwiftUI

@MainActor
final class MeetingBannerManager {
    private var panel: NSPanel?

    func show(model: AppModel) {
        hide()
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let width: CGFloat = 480
        let height: CGFloat = 116
        let x = screen.visibleFrame.midX - width / 2
        let y = screen.visibleFrame.maxY - height - 18

        let panel = NSPanel(
            contentRect: NSRect(x: x, y: y, width: width, height: height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: MeetingBannerView(model: model))
        panel.orderFrontRegardless()
        self.panel = panel
    }

    func hide() {
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
    }
}
