import Foundation

struct CacheStatistics: Equatable, Sendable {
    var chapterCount: Int
    var imageCount: Int
    var totalBytes: Int

    init(chapterCount: Int = 0, imageCount: Int = 0, totalBytes: Int = 0) {
        self.chapterCount = chapterCount
        self.imageCount = imageCount
        self.totalBytes = totalBytes
    }
}

struct CachedChapter: Sendable {
    let detail: ChapterDetail
    let document: ChapterDocument
    let isExpired: Bool
}

actor ChapterCache {
    private struct Payload: Codable, Sendable {
        let detail: ChapterDetail
        let document: ChapterDocument
    }

    private struct Metadata: Codable, Sendable {
        let bookID: Int
        let chapterID: Int
        let bodyVersion: Int
        let savedAt: Date
        var lastAccess: Date
        let size: Int
    }

    private struct MetadataEntry {
        let key: String
        var metadata: Metadata
    }

    private let directory: URL
    private let ttl: TimeInterval
    private let capacity: Int

    init(scope: String) {
        directory = FileStore.cache(scope: scope, subdirectory: "chapters").directory
        ttl = 7 * 24 * 60 * 60
        capacity = 300 * 1024 * 1024
    }

    init(
        directory: URL,
        ttl: TimeInterval = 7 * 24 * 60 * 60,
        capacity: Int = 300 * 1024 * 1024
    ) {
        self.directory = directory
        self.ttl = ttl
        self.capacity = capacity
    }

    func chapter(bookID: Int, chapterID: Int, now: Date = .now) throws -> CachedChapter? {
        let key = Self.key(bookID: bookID, chapterID: chapterID)
        guard var metadata = try loadMetadata(key: key),
              let payload = try loadPayload(key: key) else {
            return nil
        }
        let expired = now.timeIntervalSince(metadata.savedAt) > ttl
        metadata.lastAccess = now
        try? saveMetadata(metadata, key: key)
        return CachedChapter(detail: payload.detail, document: payload.document, isExpired: expired)
    }

    func store(
        bookID: Int,
        detail: ChapterDetail,
        document: ChapterDocument,
        savedAt: Date = .now
    ) throws {
        try FileStore(directory: directory).prepare()
        let key = Self.key(bookID: bookID, chapterID: document.id)
        let payload = Payload(detail: detail, document: document)
        let data = try JSONEncoder().encode(payload)
        try data.write(to: payloadURL(key: key), options: .atomic)
        let metadata = Metadata(
            bookID: bookID,
            chapterID: document.id,
            bodyVersion: document.bodyVersion,
            savedAt: savedAt,
            lastAccess: savedAt,
            size: data.count
        )
        try saveMetadata(metadata, key: key)
        try evictIfNeeded()
    }

    func remove(bookID: Int, chapterID: Int) throws {
        try delete(key: Self.key(bookID: bookID, chapterID: chapterID))
    }

    func cachedChapterIDs(bookID: Int) throws -> [Int] {
        try metadataEntries()
            .filter { $0.metadata.bookID == bookID }
            .map { $0.metadata.chapterID }
            .sorted()
    }

    func clear(bookID: Int) throws {
        for entry in try metadataEntries() where entry.metadata.bookID == bookID {
            try? delete(key: entry.key)
        }
    }

    func clearAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return
        }
        try FileManager.default.removeItem(at: directory)
    }

    func totalSize() throws -> Int {
        try metadataEntries().reduce(0) { $0 + $1.metadata.size }
    }

    func statistics() throws -> CacheStatistics {
        let entries = try metadataEntries()
        return CacheStatistics(
            chapterCount: entries.count,
            imageCount: 0,
            totalBytes: entries.reduce(0) { $0 + $1.metadata.size }
        )
    }

    private func evictIfNeeded() throws {
        var entries = try metadataEntries()
        var total = entries.reduce(0) { $0 + $1.metadata.size }
        guard total > capacity else {
            return
        }
        entries.sort { $0.metadata.lastAccess < $1.metadata.lastAccess }
        for entry in entries {
            guard total > capacity else {
                break
            }
            try? delete(key: entry.key)
            total -= entry.metadata.size
        }
    }

    private func metadataEntries() throws -> [MetadataEntry] {
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return []
        }
        let urls = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        return urls.compactMap { url in
            guard url.lastPathComponent.hasSuffix(".meta.json"),
                  let data = try? Data(contentsOf: url),
                  let metadata = try? JSONDecoder().decode(Metadata.self, from: data) else {
                return nil
            }
            let key = String(url.lastPathComponent.dropLast(".meta.json".count))
            return MetadataEntry(key: key, metadata: metadata)
        }
    }

    private func loadMetadata(key: String) throws -> Metadata? {
        let url = metadataURL(key: key)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Metadata.self, from: data)
    }

    private func saveMetadata(_ metadata: Metadata, key: String) throws {
        let data = try JSONEncoder().encode(metadata)
        try data.write(to: metadataURL(key: key), options: .atomic)
    }

    private func loadPayload(key: String) throws -> Payload? {
        let url = payloadURL(key: key)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Payload.self, from: data)
    }

    private func delete(key: String) throws {
        let fileManager = FileManager.default
        for url in [payloadURL(key: key), metadataURL(key: key)]
        where fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
    }

    private func payloadURL(key: String) -> URL {
        directory.appendingPathComponent("\(key).chapter.json")
    }

    private func metadataURL(key: String) -> URL {
        directory.appendingPathComponent("\(key).meta.json")
    }

    private static func key(bookID: Int, chapterID: Int) -> String {
        "\(bookID)-\(chapterID)"
    }
}
