import Foundation

actor ProgressStore {
    private static let file = "progress.json"
    private let store: FileStore

    init(scope: String) {
        store = .applicationSupport(scope: scope)
    }

    init(directory: URL) {
        store = FileStore(directory: directory)
    }

    func all() throws -> [ReadingProgress] {
        try store.load([ReadingProgress].self, from: Self.file) ?? []
    }

    func progress(bookID: Int) throws -> ReadingProgress? {
        try all().first { $0.bookID == bookID }
    }

    func save(_ progress: ReadingProgress) throws {
        var records = try all()
        records.removeAll { $0.bookID == progress.bookID }
        records.append(progress)
        try store.save(records, to: Self.file)
    }

    func remove(bookID: Int) throws {
        var records = try all()
        records.removeAll { $0.bookID == bookID }
        try store.save(records, to: Self.file)
    }
}
