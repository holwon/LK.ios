import CryptoKit
import Foundation

actor ImageCache {
    private struct Metadata: Codable, Sendable {
        let url: String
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
        directory = FileStore.cache(scope: scope, subdirectory: "images").directory
        ttl = 30 * 24 * 60 * 60
        capacity = 100 * 1024 * 1024
    }

    init(
        directory: URL,
        ttl: TimeInterval = 30 * 24 * 60 * 60,
        capacity: Int = 100 * 1024 * 1024
    ) {
        self.directory = directory
        self.ttl = ttl
        self.capacity = capacity
    }

    func data(for url: URL, now: Date = .now) throws -> Data? {
        let key = Self.key(for: url)
        guard var metadata = try loadMetadata(key: key),
              now.timeIntervalSince(metadata.savedAt) <= ttl else {
            return nil
        }
        let fileURL = payloadURL(key: key)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }
        metadata.lastAccess = now
        try? saveMetadata(metadata, key: key)
        return try Data(contentsOf: fileURL)
    }

    func store(_ data: Data, for url: URL, savedAt: Date = .now) throws {
        try FileStore(directory: directory).prepare()
        let key = Self.key(for: url)
        try data.write(to: payloadURL(key: key), options: .atomic)
        let metadata = Metadata(
            url: url.absoluteString,
            savedAt: savedAt,
            lastAccess: savedAt,
            size: data.count
        )
        try saveMetadata(metadata, key: key)
        try evictIfNeeded()
    }

    func totalSize() throws -> Int {
        try metadataEntries().reduce(0) { $0 + $1.metadata.size }
    }

    func statistics() throws -> CacheStatistics {
        let entries = try metadataEntries()
        return CacheStatistics(
            chapterCount: 0,
            imageCount: entries.count,
            totalBytes: entries.reduce(0) { $0 + $1.metadata.size }
        )
    }

    func clearAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return
        }
        try FileManager.default.removeItem(at: directory)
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

    private func delete(key: String) throws {
        let fileManager = FileManager.default
        for url in [payloadURL(key: key), metadataURL(key: key)]
        where fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
    }

    private func payloadURL(key: String) -> URL {
        directory.appendingPathComponent("\(key).image")
    }

    private func metadataURL(key: String) -> URL {
        directory.appendingPathComponent("\(key).meta.json")
    }

    private static func key(for url: URL) -> String {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
