import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct FarawayApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var settingsStore: SettingsStore
    @StateObject private var statisticsStore: StatisticsStore
    @StateObject private var model: AppModel

    init() {
        let settings = SettingsStore()
        let statistics = StatisticsStore()
        _settingsStore = StateObject(wrappedValue: settings)
        _statisticsStore = StateObject(wrappedValue: statistics)
        _model = StateObject(wrappedValue: AppModel(settingsStore: settings, statisticsStore: statistics))
    }

    var body: some Scene {
        WindowGroup("Faraway", id: "main") {
            RootView(model: model, settingsStore: settingsStore)
                .task { model.start() }
        }
        .defaultSize(width: 980, height: 680)
        .commands {
            CommandMenu("Break") {
                Button("Take a Break Now") { model.takeBreakNow() }
                    .keyboardShortcut("b", modifiers: [.command, .shift])

                Button("Pause for 30 Minutes") { model.pause(for: 30 * 60) }
                    .keyboardShortcut("p", modifiers: [.command, .shift])

                Button("Reset Timer") { model.resetTimer() }
            }
        }

        MenuBarExtra {
            MenuBarView(model: model)
        } label: {
            Label("Faraway", systemImage: model.menuBarSymbol)
        }

        Settings {
            SettingsView(model: model)
        }
    }
}
