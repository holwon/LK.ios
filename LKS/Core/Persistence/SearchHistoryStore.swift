import Foundation

actor SearchHistoryStore {
    private static let file = "search-history.json"
    private let store: FileStore

    init(scope: String) {
        store = .applicationSupport(scope: scope)
    }

    init(directory: URL) {
        store = FileStore(directory: directory)
    }

    func terms() throws -> [String] {
        try store.load([String].self, from: Self.file) ?? []
    }

    func add(_ term: String) throws {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }
        var records = try terms()
        records.removeAll { $0 == trimmed }
        records.insert(trimmed, at: 0)
        try store.save(Array(records.prefix(20)), to: Self.file)
    }

    func clear() throws {
        try store.save([String](), to: Self.file)
    }
}
