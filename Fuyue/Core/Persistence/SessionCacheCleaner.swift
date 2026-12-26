import Foundation

struct SessionCacheCleaner: Sendable {
    let applicationSupportBase: URL?
    let cachesBase: URL?

    static var live: SessionCacheCleaner {
        SessionCacheCleaner(
            applicationSupportBase: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first,
            cachesBase: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        )
    }

    func clear(uid: Int) {
        let fileManager = FileManager.default
        if let applicationSupportBase {
            try? fileManager.removeItem(at: scopedURL(base: applicationSupportBase, uid: uid))
        }
        if let cachesBase {
            try? fileManager.removeItem(at: scopedURL(base: cachesBase, uid: uid))
        }
    }

    private func scopedURL(base: URL, uid: Int) -> URL {
        base
            .appendingPathComponent("Fuyue", isDirectory: true)
            .appendingPathComponent(String(uid), isDirectory: true)
    }
}
