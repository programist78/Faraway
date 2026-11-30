import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var statisticsStore: StatisticsStore
    @Environment(\.openWindow) private var openWindow

    init(model: AppModel) {
        self.model = model
        _statisticsStore = ObservedObject(wrappedValue: model.statisticsStore)
    }

    var body: some View {
        Text("Next break in \(TimeText.countdown(model.nextCountdownSeconds))")
            .font(.headline.monospacedDigit())
        Text(model.mode.displayName)
            .foregroundStyle(.secondary)

        Divider()

        Label("Camera: \(model.cameraStatus.displayName)", systemImage: model.cameraStatus.systemImage)
        Label("Today: \(today.completedBreaks) breaks", systemImage: "checkmark.circle")

        Divider()

        Button("Take a Break Now") { model.takeBreakNow() }

        Menu("Pause") {
            Button("30 Minutes") { model.pause(for: 30 * 60) }
            Button("1 Hour") { model.pause(for: 60 * 60) }
            Button("Until Tomorrow") { model.pauseUntilTomorrow() }
        }

        if model.isManuallyPaused {
            Button("Resume Timer") { model.resume() }
        }

        Button("Reset Timer") { model.resetTimer() }

        Divider()

        Button("Open Faraway") {
            NSApp.activate(ignoringOtherApps: true)
            openWindow(id: "main")
        }

        SettingsLink { Text("Settings…") }

        Divider()

        Button("Quit Faraway") {
            NSApplication.shared.terminate(nil)
        }
    }

    private var today: StatisticsSummary { statisticsStore.summary(forDays: 1) }
}
