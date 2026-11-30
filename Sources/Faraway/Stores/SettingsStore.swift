import Foundation

@MainActor
final class SettingsStore: ObservableObject {
    @Published private(set) var settings: AppSettings

    private let defaults: UserDefaults
    private let storageKey = "Faraway.settings.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           var decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            decoded.normalize()
            settings = decoded
        } else {
            settings = AppSettings()
        }
    }

    func update(_ changes: (inout AppSettings) -> Void) {
        var next = settings
        changes(&next)
        next.normalize()
        settings = next
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
