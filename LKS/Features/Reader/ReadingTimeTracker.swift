import Foundation
import Observation

@MainActor
@Observable
final class ReadingTimeTracker {
    enum State: Equatable {
        case idle
        case tracking
        case paused
    }

    private(set) var state: State = .idle

    private var store: ReadingActivityStore
    private let tickInterval: Duration
    private let idleTimeout: Duration

    private var bookID: Int?
    private var bookTitle = ""
    private var coverURL: URL?
    private var segmentStart: Date?
    private var idlePaused = false
    private var pendingFractionalSeconds: Double = 0
    private var pendingWrites: [Task<Void, Never>] = []
    private var tickTask: Task<Void, Never>?
    private var idleTask: Task<Void, Never>?

    init(
        store: ReadingActivityStore = ReadingActivityStore(scope: "shared"),
        tickInterval: Duration = .seconds(10),
        idleTimeout: Duration = .seconds(5 * 60)
    ) {
        self.store = store
        self.tickInterval = tickInterval
        self.idleTimeout = idleTimeout
    }

    func attach(store: ReadingActivityStore) {
        guard store !== self.store else {
            return
        }
        cancelTasks()
        segmentStart = nil
        state = .idle
        self.store = store
    }

    var isTracking: Bool {
        state == .tracking
    }

    func configure(bookID: Int, bookTitle: String, coverURL: URL?) {
        if self.bookID != bookID {
            self.bookID = bookID
            self.bookTitle = bookTitle
            self.coverURL = coverURL
            return
        }
        if !bookTitle.isEmpty {
            self.bookTitle = bookTitle
        }
        if let coverURL {
            self.coverURL = coverURL
        }
    }

    func startTracking() {
        guard state != .tracking, bookID != nil else {
            return
        }
        idlePaused = false
        state = .tracking
        segmentStart = Date()
        scheduleTick()
        scheduleIdle()
    }

    func pauseTracking() {
        guard state == .tracking else {
            return
        }
        idlePaused = false
        state = .paused
        cancelTasks()
        flushSegment(finalize: true)
    }

    func pauseForIdle() {
        guard state == .tracking else {
            return
        }
        idlePaused = true
        state = .paused
        cancelTasks()
        flushSegment(finalize: true)
    }

    func resumeTracking() {
        guard state == .paused else {
            return
        }
        idlePaused = false
        state = .tracking
        segmentStart = Date()
        scheduleTick()
        scheduleIdle()
    }

    func registerInteraction() {
        if state == .paused, idlePaused {
            resumeTracking()
            return
        }
        guard state == .tracking else {
            return
        }
        scheduleIdle()
    }

    func markChapterCompleted(_ chapterID: Int) {
        guard let currentBookID = bookID, chapterID > 0 else {
            return
        }
        enqueue { await self.store.markChapterCompleted(bookID: currentBookID, chapterID: chapterID) }
    }

    func markChapterVisited(_ chapterID: Int) {
        guard let currentBookID = bookID, chapterID > 0 else {
            return
        }
        enqueue { await self.store.markChapterVisited(bookID: currentBookID, chapterID: chapterID) }
    }

    func stop() {
        guard state != .idle else {
            return
        }
        cancelTasks()
        flushSegment(finalize: true)
        state = .idle
    }

    func settle() async {
        for task in pendingWrites {
            await task.value
        }
        pendingWrites.removeAll()
    }

    private func scheduleTick() {
        tickTask?.cancel()
        let interval = tickInterval
        tickTask = Task { [weak self] in
            while true {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled else {
                    return
                }
                await self?.flushSegment()
            }
        }
    }

    private func scheduleIdle() {
        idleTask?.cancel()
        let timeout = idleTimeout
        idleTask = Task { [weak self] in
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled else {
                return
            }
            await self?.pauseForIdle()
        }
    }

    private func cancelTasks() {
        tickTask?.cancel()
        tickTask = nil
        idleTask?.cancel()
        idleTask = nil
    }

    private func flushSegment(finalize: Bool = false) {
        guard let start = segmentStart else {
            return
        }
        let elapsed = Date().timeIntervalSince(start)
        segmentStart = Date()
        guard let bookID else {
            return
        }
        pendingFractionalSeconds += elapsed
        let wholeSeconds = finalize
            ? Int(pendingFractionalSeconds.rounded(.up))
            : Int(pendingFractionalSeconds)
        guard wholeSeconds > 0 else {
            return
        }
        pendingFractionalSeconds -= Double(wholeSeconds)
        if finalize {
            pendingFractionalSeconds = 0
        }
        guard let resolvedBookID = self.bookID else {
            return
        }
        enqueue {
            await self.store.recordReading(
                seconds: wholeSeconds,
                bookID: resolvedBookID,
                bookTitle: self.bookTitle,
                coverURL: self.coverURL
            )
        }
    }

    private func enqueue(_ work: @escaping @MainActor () async -> Void) {
        let task = Task { await work() }
        pendingWrites.append(task)
        Task { [weak self] in
            await task.value
            await MainActor.run {
                self?.pendingWrites.removeAll { $0 == task }
            }
        }
    }
}
