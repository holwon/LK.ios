import Foundation

actor ReaderSettingsStore {
    private static let file = "reader-settings.json"
    private let store: FileStore

    init(scope: String) {
        store = .applicationSupport(scope: scope)
    }

    init(directory: URL) {
        store = FileStore(directory: directory)
    }

    func load() throws -> ReaderSettings? {
        try store.load(ReaderSettings.self, from: Self.file)?.clamped
    }

    func save(_ settings: ReaderSettings) throws {
        try store.save(settings.clamped, to: Self.file)
    }
}

extension ReaderSettings {
    var clamped: ReaderSettings {
        var copy = self
        copy.fontSize = Self.clamp(fontSize, lower: 14, upper: 24, fallback: 18)
        copy.lineHeight = Self.clamp(lineHeight, lower: 1.2, upper: 2.2, fallback: 2.0)
        return copy
    }

    private static func clamp(_ value: Double, lower: Double, upper: Double, fallback: Double) -> Double {
        guard value.isFinite else {
            return fallback
        }
        return min(max(value, lower), upper)
    }
}
