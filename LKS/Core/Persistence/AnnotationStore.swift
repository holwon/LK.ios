import Foundation

actor AnnotationStore {
    private static let file = "annotations.json"
    private let store: FileStore
    private var memoryCache: [Annotation]?

    init(scope: String) {
        store = .applicationSupport(scope: scope)
    }

    init(directory: URL) {
        store = FileStore(directory: directory)
    }

    func all() throws -> [Annotation] {
        if let memoryCache {
            return memoryCache
        }
        let records = try store.load([Annotation].self, from: Self.file) ?? []
        memoryCache = records
        return records
    }

    func annotations(bookID: Int) throws -> [Annotation] {
        try all()
            .filter { $0.bookID == bookID }
            .sorted { lhs, rhs in
                if lhs.chapterID != rhs.chapterID { return lhs.chapterID < rhs.chapterID }
                return lhs.anchorStart < rhs.anchorStart
            }
    }

    func groupedByBook() throws -> [(bookID: Int, title: String, annotations: [Annotation])] {
        let records = try all()
        let bookIDs = Array(Set(records.map(\.bookID))).sorted()
        return bookIDs.compactMap { bookID in
            let items = records.filter { $0.bookID == bookID }
            guard !items.isEmpty else { return nil }
            let title = items.compactMap { $0.chapterTitle.isEmpty ? nil : $0.chapterTitle }.first ?? ""
            return (bookID, title, items)
        }
    }

    func save(_ annotation: Annotation) throws {
        var records = try all()
        records.removeAll { $0.id == annotation.id }
        records.append(annotation)
        try persist(records)
    }

    func save(_ annotations: [Annotation]) throws {
        var records = try all()
        for annotation in annotations {
            records.removeAll { $0.id == annotation.id }
            records.append(annotation)
        }
        try persist(records)
    }

    func remove(id: UUID) throws {
        var records = try all()
        records.removeAll { $0.id == id }
        try persist(records)
    }

    func clear() throws {
        try persist([])
    }

    private func persist(_ records: [Annotation]) throws {
        try store.save(records, to: Self.file)
        memoryCache = records
    }
}
