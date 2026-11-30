import SwiftUI

struct RootView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var settingsStore: SettingsStore

    var body: some View {
        Group {
            if settingsStore.settings.hasCompletedOnboarding {
                DashboardView(model: model)
            } else {
                OnboardingView(model: model)
            }
        }
        .preferredColorScheme(preferredColorScheme)
    }

    private var preferredColorScheme: ColorScheme? {
        switch settingsStore.settings.theme {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
