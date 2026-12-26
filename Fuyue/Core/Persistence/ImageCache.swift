import CryptoKit
import Foundation

actor ImageCache {
    private let directory: URL
    private let ttl: TimeInterval

    init(scope: String) {
        directory = FileStore.cache(scope: scope, subdirectory: "images").directory
        ttl = 30 * 24 * 60 * 60
    }

    init(directory: URL, ttl: TimeInterval = 30 * 24 * 60 * 60) {
        self.directory = directory
        self.ttl = ttl
    }

    func data(for url: URL) throws -> Data? {
        let fileURL = fileURL(for: url)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }
        let values = try fileURL.resourceValues(forKeys: [.contentModificationDateKey])
        if let modifiedAt = values.contentModificationDate, Date().timeIntervalSince(modifiedAt) > ttl {
            try? FileManager.default.removeItem(at: fileURL)
            return nil
        }
        return try Data(contentsOf: fileURL)
    }

    func store(_ data: Data, for url: URL) throws {
        try FileStore(directory: directory).prepare()
        try data.write(to: fileURL(for: url), options: .atomic)
    }

    func removeAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return
        }
        try FileManager.default.removeItem(at: directory)
    }

    private func fileURL(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(name)
    }
}
