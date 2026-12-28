import Foundation

struct RawReadingActivity: Codable, Hashable, Sendable {
    var dailySeconds: [String: Int] = [:]
    var bookSeconds: [Int: Int] = [:]
    var bookTitles: [Int: String] = [:]
    var completedChapters: [String] = []
}

actor ReadingActivityStore {
    private static let file = "reading-stats.json"

    private let store: FileStore
    private let flushInterval: Duration
    private var raw = RawReadingActivity()
    private var flushTask: Task<Void, Never>?

    init(scope: String, flushInterval: Duration = .seconds(30)) {
        store = .applicationSupport(scope: scope)
        self.flushInterval = flushInterval
    }

    init(directory: URL, flushInterval: Duration = .seconds(30)) {
        store = FileStore(directory: directory)
        self.flushInterval = flushInterval
    }

    func recordReading(seconds: Int, bookID: Int, bookTitle: String, at date: Date = .now) {
        guard seconds > 0 else {
            return
        }
        let key = Formatting.dateKey(date)
        raw.dailySeconds[key, default: 0] += seconds
        raw.bookSeconds[bookID, default: 0] += seconds
        if !bookTitle.isEmpty {
            raw.bookTitles[bookID] = bookTitle
        }
        scheduleFlush()
    }

    func markChapterCompleted(bookID: Int, chapterID: Int) {
        let key = "\(bookID):\(chapterID)"
        guard !raw.completedChapters.contains(key) else {
            return
        }
        raw.completedChapters.append(key)
        scheduleFlush()
    }

    func snapshot() -> RawReadingActivity {
        raw
    }

    func clear() {
        flushTask?.cancel()
        flushTask = nil
        raw = RawReadingActivity()
        try? persist()
    }

    func flush() {
        flushTask?.cancel()
        flushTask = nil
        try? persist()
    }

    private func scheduleFlush() {
        flushTask?.cancel()
        let interval = flushInterval
        flushTask = Task { [weak self] in
            try? await Task.sleep(for: interval)
            guard !Task.isCancelled else {
                return
            }
            await self?.flush()
        }
    }

    private func persist() throws {
        try store.save(raw, to: Self.file)
    }
}
