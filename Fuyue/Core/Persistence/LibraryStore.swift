import Foundation

actor LibraryStore {
    private static let shelfFile = "shelf.json"
    private static let historyFile = "history.json"
    private let store: FileStore

    init(scope: String) {
        store = .applicationSupport(scope: scope)
    }

    init(directory: URL) {
        store = FileStore(directory: directory)
    }

    func shelf() throws -> [ShelfRecord] {
        try store.load([ShelfRecord].self, from: Self.shelfFile) ?? []
    }

    func saveShelf(_ records: [ShelfRecord]) throws {
        try store.save(records, to: Self.shelfFile)
    }

    func history() throws -> [HistoryRecord] {
        try store.load([HistoryRecord].self, from: Self.historyFile) ?? []
    }

    func saveHistory(_ records: [HistoryRecord]) throws {
        try store.save(records, to: Self.historyFile)
    }
}
