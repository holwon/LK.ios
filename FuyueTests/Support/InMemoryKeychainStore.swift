import Foundation
@testable import Fuyue

final class InMemoryKeychainStore: KeychainStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: Data] = [:]

    init(storage: [String: Data] = [:]) {
        self.storage = storage
    }

    func read(key: String) -> Data? {
        lock.withLock {
            storage[key]
        }
    }

    func write(_ data: Data, key: String) throws {
        lock.withLock {
            storage[key] = data
        }
    }

    func delete(key: String) {
        lock.withLock {
            storage.removeValue(forKey: key)
        }
    }

    func contains(key: String) -> Bool {
        read(key: key) != nil
    }
}
