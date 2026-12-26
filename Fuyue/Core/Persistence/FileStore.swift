import Foundation

struct FileStore: Sendable {
    let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    static func applicationSupport(scope: String) -> FileStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return FileStore(directory: base.appendingPathComponent("Fuyue", isDirectory: true).appendingPathComponent(scope, isDirectory: true))
    }

    static func cache(scope: String, subdirectory: String) -> FileStore {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return FileStore(directory: base
            .appendingPathComponent("Fuyue", isDirectory: true)
            .appendingPathComponent(scope, isDirectory: true)
            .appendingPathComponent(subdirectory, isDirectory: true))
    }

    func load<T: Decodable>(_ type: T.Type, from file: String) throws -> T? {
        let url = directory.appendingPathComponent(file)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(T.self, from: data)
    }

    func save<T: Encodable>(_ value: T, to file: String) throws {
        try prepare()
        let data = try JSONEncoder().encode(value)
        try data.write(to: directory.appendingPathComponent(file), options: .atomic)
    }

    func remove(_ file: String) throws {
        let url = directory.appendingPathComponent(file)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return
        }
        try FileManager.default.removeItem(at: url)
    }

    func prepare() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var url = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }
}
