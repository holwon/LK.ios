import Foundation

final class ReadAloudSettingsStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "read-aloud.settings.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> ReadAloudSettings {
        guard let data = defaults.data(forKey: key),
              let settings = try? JSONDecoder().decode(ReadAloudSettings.self, from: data) else {
            return ReadAloudSettings()
        }
        return settings
    }


    func save(_ settings: ReadAloudSettings) {
        guard let data = try? JSONEncoder().encode(settings) else {
            return
        }
        defaults.set(data, forKey: key)
    }
}
