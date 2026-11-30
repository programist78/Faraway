import Foundation
import ServiceManagement

@MainActor
final class LaunchAtLoginService: ObservableObject {
    @Published private(set) var statusMessage = "Not configured"
    @Published private(set) var lastError: String?

    init() {
        refresh()
    }

    func sync(enabled: Bool) {
        lastError = nil
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            lastError = error.localizedDescription
        }
        refresh()
    }

    func refresh() {
        switch SMAppService.mainApp.status {
        case .enabled:
            statusMessage = "Enabled"
        case .requiresApproval:
            statusMessage = "Approval required in System Settings"
        case .notRegistered:
            statusMessage = "Disabled"
        case .notFound:
            statusMessage = "Available after the app is installed"
        @unknown default:
            statusMessage = "Unavailable"
        }
    }
}
