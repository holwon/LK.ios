import Foundation

struct RawReadingActivity: Codable, Hashable, Sendable {
    var dailySeconds: [String: Int] = [:]
    var bookSeconds: [Int: Int] = [:]
    var bookTitles: [Int: String] = [:]
    var bookCovers: [Int: String] = [:]
    var completedChapters: [String] = []
    var visitedChapters: [String]? = nil
}

actor ReadingActivityStore {
    private static let file = "reading-stats.json"

    private var store: FileStore
    private var usesApplicationSupport: Bool
    private let flushInterval: Duration
    private var raw = RawReadingActivity()
    private var loaded = false
    private var flushTask: Task<Void, Never>?

    init(scope: String, flushInterval: Duration = .seconds(30)) {
        store = .applicationSupport(scope: scope)
        usesApplicationSupport = true
        self.flushInterval = flushInterval
    }

    init(directory: URL, flushInterval: Duration = .seconds(30)) {
        store = FileStore(directory: directory)
        usesApplicationSupport = false
        self.flushInterval = flushInterval
    }

    func useScope(_ scope: String) {
        guard usesApplicationSupport else {
            return
        }
        store = .applicationSupport(scope: scope)
        flushTask?.cancel()
        flushTask = nil
        raw = RawReadingActivity()
        loaded = false
    }

    func recordReading(
        seconds: Int,
        bookID: Int,
        bookTitle: String,
        coverURL: URL? = nil,
        at date: Date = .now
    ) {
        guard seconds > 0 else {
            return
        }
        try? ensureLoaded()
        let key = Formatting.dateKey(date)
        raw.dailySeconds[key, default: 0] += seconds
        raw.bookSeconds[bookID, default: 0] += seconds
        if !bookTitle.isEmpty {
            raw.bookTitles[bookID] = bookTitle
        }
        if let coverURL {
            raw.bookCovers[bookID] = coverURL.absoluteString
        }
        scheduleFlush()
    }

    func markChapterCompleted(bookID: Int, chapterID: Int) {
        try? ensureLoaded()
        let key = "\(bookID):\(chapterID)"
        guard !raw.completedChapters.contains(key) else {
            return
        }
        raw.completedChapters.append(key)
        scheduleFlush()
    }

    func markChapterVisited(bookID: Int, chapterID: Int) {
        markChaptersVisited(bookID: bookID, chapterIDs: [chapterID])
    }

    func markChaptersVisited(bookID: Int, chapterIDs: [Int]) {
        try? ensureLoaded()
        var visited = raw.visitedChapters ?? []
        var seen = Set(visited)
        var added: [String] = []
        for chapterID in chapterIDs where chapterID > 0 {
            let key = "\(bookID):\(chapterID)"
            if seen.insert(key).inserted {
                added.append(key)
            }
        }
        guard !added.isEmpty else {
            return
        }
        visited.append(contentsOf: added)
        raw.visitedChapters = visited
        scheduleFlush()
    }

    func snapshot() -> RawReadingActivity {
        try? ensureLoaded()
        return raw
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

    private func ensureLoaded() throws {
        guard !loaded else {
            return
        }
        if let stored = try store.load(RawReadingActivity.self, from: Self.file) {
            raw = stored
        }
        loaded = true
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
