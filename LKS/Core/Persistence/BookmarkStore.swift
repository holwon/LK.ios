import Foundation

actor BookmarkStore {
    private static let file = "bookmarks.json"
    private let store: FileStore

    init(scope: String) {
        store = .applicationSupport(scope: scope)
    }

    init(directory: URL) {
        store = FileStore(directory: directory)
    }

    func all() throws -> [Bookmark] {
        try store.load([Bookmark].self, from: Self.file) ?? []
    }

    func bookmarks(bookID: Int) throws -> [Bookmark] {
        try all()
            .filter { $0.bookID == bookID }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func save(_ bookmark: Bookmark) throws {
        var records = try all()
        records.removeAll { $0.id == bookmark.id }
        records.append(bookmark)
        try store.save(records, to: Self.file)
    }

    func remove(id: UUID) throws {
        var records = try all()
        records.removeAll { $0.id == id }
        try store.save(records, to: Self.file)
    }

    func replaceBookRecords(_ bookmarks: [Bookmark], bookID: Int) throws {
        var records = try all()
        records.removeAll { $0.bookID == bookID }
        records.append(contentsOf: bookmarks)
        try store.save(records, to: Self.file)
    }

    func updateServerID(for id: UUID, serverID: String?, label: String?) throws {
        var records = try all()
        guard let index = records.firstIndex(where: { $0.id == id }) else {
            return
        }
        records[index].serverID = serverID
        records[index].label = label
        try store.save(records, to: Self.file)
    }
}
