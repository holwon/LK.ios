import CryptoKit
import Foundation

actor ChapterCache {
    private let directory: URL
    private let ttl: TimeInterval

    init(scope: String) {
        directory = FileStore.cache(scope: scope, subdirectory: "chapters").directory
        ttl = 7 * 24 * 60 * 60
    }

    init(directory: URL, ttl: TimeInterval = 7 * 24 * 60 * 60) {
        self.directory = directory
        self.ttl = ttl
    }

    func data(for key: String) throws -> Data? {
        let url = fileURL(for: key)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        let values = try url.resourceValues(forKeys: [.contentModificationDateKey])
        if let modifiedAt = values.contentModificationDate, Date().timeIntervalSince(modifiedAt) > ttl {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
        return try Data(contentsOf: url)
    }

    func store(_ data: Data, for key: String) throws {
        try FileStore(directory: directory).prepare()
        try data.write(to: fileURL(for: key), options: .atomic)
    }

    func removeAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return
        }
        try FileManager.default.removeItem(at: directory)
    }

    private func fileURL(for key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(name)
    }
}
