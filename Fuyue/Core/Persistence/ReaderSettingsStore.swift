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
        try store.load(ReaderSettings.self, from: Self.file)
    }

    func save(_ settings: ReaderSettings) throws {
        try store.save(settings, to: Self.file)
    }
}
