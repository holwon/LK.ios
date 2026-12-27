import Foundation

actor LibraryStore {
    private static let shelfFile = "shelf.json"
    private static let historyFile = "history.json"
    private var store: FileStore
    private let usesApplicationSupport: Bool

    init(scope: String) {
        store = .applicationSupport(scope: scope)
        usesApplicationSupport = true
    }

    init(directory: URL) {
        store = FileStore(directory: directory)
        usesApplicationSupport = false
    }

    func useScope(_ scope: String) {
        guard usesApplicationSupport else {
            return
        }
        store = .applicationSupport(scope: scope)
    }

    func shelf() throws -> [ShelfRecord] {
        try store.load([ShelfRecord].self, from: Self.shelfFile) ?? []
    }

    func saveShelf(_ records: [ShelfRecord]) throws {
        try store.save(records, to: Self.shelfFile)
    }

    func shelfRecord(bookID: Int) throws -> ShelfRecord? {
        try shelf().first { $0.bookID == bookID }
    }

    func upsertShelf(_ record: ShelfRecord) throws {
        var records = try shelf()
        records.removeAll { $0.bookID == record.bookID }
        records.append(record)
        try saveShelf(records)
    }

    func removeShelf(bookID: Int) throws {
        var records = try shelf()
        records.removeAll { $0.bookID == bookID }
        try saveShelf(records)
    }

    func mergeShelf(_ records: [ShelfRecord]) throws {
        var current = try shelf()
        let existingIDs = Set(current.map(\.bookID))
        current.append(contentsOf: records.filter { !existingIDs.contains($0.bookID) })
        try saveShelf(current)
    }

    func history() throws -> [HistoryRecord] {
        try store.load([HistoryRecord].self, from: Self.historyFile) ?? []
    }

    func saveHistory(_ records: [HistoryRecord]) throws {
        try store.save(records, to: Self.historyFile)
    }

    func historyRecord(bookID: Int) throws -> HistoryRecord? {
        try history().first { $0.bookID == bookID }
    }

    func upsertHistory(_ record: HistoryRecord) throws {
        var records = try history()
        records.removeAll { $0.bookID == record.bookID }
        records.append(record)
        try saveHistory(records)
    }

    func removeHistory(bookID: Int) throws {
        var records = try history()
        records.removeAll { $0.bookID == bookID }
        try saveHistory(records)
    }

    func mergeHistory(_ records: [HistoryRecord]) throws {
        var current = try history()
        let existingIDs = Set(current.map(\.bookID))
        current.append(contentsOf: records.filter { !existingIDs.contains($0.bookID) })
        try saveHistory(current)
    }
}
