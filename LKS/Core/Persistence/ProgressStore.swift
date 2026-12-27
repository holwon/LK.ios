import Foundation

actor ProgressStore {
    private struct Pending {
        let progress: ReadingProgress
        let sync: (@Sendable (ReadingProgress) async -> Void)?
    }

    private static let file = "progress.json"
    private let store: FileStore
    private let debounce: Duration
    private var pending: [Int: Pending] = [:]
    private var flushTask: Task<Void, Never>?

    init(scope: String, debounce: Duration = .milliseconds(800)) {
        store = .applicationSupport(scope: scope)
        self.debounce = debounce
    }

    init(directory: URL, debounce: Duration = .milliseconds(800)) {
        store = FileStore(directory: directory)
        self.debounce = debounce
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

    func scheduleSave(
        _ progress: ReadingProgress,
        sync: (@Sendable (ReadingProgress) async -> Void)? = nil
    ) {
        pending[progress.bookID] = Pending(progress: progress, sync: sync)
        flushTask?.cancel()
        flushTask = Task { [weak self, debounce] in
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else {
                return
            }
            await self?.flushPending()
        }
    }

    func flush() async {
        flushTask?.cancel()
        flushTask = nil
        await flushPending()
    }

    func remove(bookID: Int) throws {
        var records = try all()
        records.removeAll { $0.bookID == bookID }
        try store.save(records, to: Self.file)
    }

    private func flushPending() async {
        let items = pending.values
        pending.removeAll()
        for item in items {
            try? save(item.progress)
            if let sync = item.sync {
                await sync(item.progress)
            }
        }
    }
}
