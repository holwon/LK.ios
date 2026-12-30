import Foundation
import Observation

actor ConcurrencyGate {
    private let limit: Int
    private var active = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) {
        self.limit = max(1, limit)
    }

    func enter() async {
        if active < limit {
            active += 1
            return
        }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func leave() {
        if let next = waiters.first {
            waiters.removeFirst()
            next.resume()
            return
        }
        active = max(0, active - 1)
    }
}

@MainActor
@Observable
final class BookSearchViewModel {
    enum Phase: Equatable {
        case idle
        case searching
        case done
        case allFailed(String)
    }

    struct Progress: Equatable {
        let completed: Int
        let total: Int
        let hits: Int
    }

    private(set) var keyword = ""
    private(set) var phase: Phase = .idle
    private(set) var result = BookSearchResult()
    private(set) var progress = Progress(completed: 0, total: 0, hits: 0)
    private(set) var failedChapterIDs: [Int] = []

    let bookID: Int
    private let chapterCache: ChapterCache?
    private let currentChapterID: Int?
    private let currentChapterTitle: String
    private let currentDocument: ChapterDocument?
    private var api: (any APIClient)?
    private var catalog: [Int] = []
    private var titles: [Int: String] = [:]
    private var catalogProvider: (() async -> (chapterIDs: [Int], titles: [Int: String]))?
    private var documents: [Int: ChapterDocument] = [:]
    private var debounceTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var generation = 0
    private var failedSet: Set<Int> = []
    private(set) var scope: BookSearchScope

    init(
        bookID: Int,
        chapterCache: ChapterCache?,
        currentChapterID: Int? = nil,
        currentChapterTitle: String = "",
        currentDocument: ChapterDocument? = nil,
        scope: BookSearchScope = .currentChapter
    ) {
        self.bookID = bookID
        self.chapterCache = chapterCache
        self.currentChapterID = currentChapterID
        self.currentChapterTitle = currentChapterTitle
        self.currentDocument = currentDocument
        self.scope = scope
    }

    var isSearching: Bool {
        if case .searching = phase {
            return true
        }
        return false
    }

    var trimmedKeyword: String {
        keyword.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var hasResults: Bool {
        !result.hitsByChapter.isEmpty
    }

    var hasInput: Bool {
        !trimmedKeyword.isEmpty
    }

    var statusText: String {
        switch phase {
        case .idle:
            return ""
        case .searching:
            guard progress.total > 0 else {
                return "正在准备搜索…"
            }
            return "正在搜索 \(progress.completed)/\(progress.total) 章，命中 \(progress.hits) 处"
        case .done:
            if result.totalHits == 0 {
                if result.failedCount > 0, result.searchedCount == 0 {
                    return "全部章节加载失败，请检查网络后重试"
                }
                if scope == .currentChapter {
                    return hasInput ? "本章没有找到「\(trimmedKeyword)」" : ""
                }
                return hasInput ? "没有找到「\(trimmedKeyword)」" : ""
            }
            if scope == .currentChapter {
                return "本章共找到 \(result.totalHits) 处"
            }
            return "共找到 \(result.totalHits) 处"
        case .allFailed(let message):
            return message
        }
    }

    var warningText: String? {
        var parts: [String] = []
        if result.skippedLockedCount > 0 {
            parts.append("跳过锁定章节 \(result.skippedLockedCount) 章")
        }
        if result.failedCount > 0 {
            parts.append("\(result.failedCount) 章加载失败")
        }
        return parts.isEmpty ? nil : parts.joined(separator: "，")
    }

    func attach(api: any APIClient, catalog: [Int], titles: [Int: String]) {
        self.api = api
        self.catalog = catalog
        self.titles = titles
        catalogProvider = nil
    }

    func attach(
        api: any APIClient,
        catalogProvider: @escaping () async -> (chapterIDs: [Int], titles: [Int: String])
    ) {
        self.api = api
        self.catalogProvider = catalogProvider
    }

    func setScope(_ newScope: BookSearchScope) {
        guard scope != newScope else {
            return
        }
        scope = newScope
        generation += 1
        debounceTask?.cancel()
        searchTask?.cancel()
        searchTask = nil
        failedChapterIDs = []
        failedSet = []
        result = BookSearchResult()
        progress = Progress(completed: 0, total: 0, hits: 0)
        phase = .idle
        guard hasInput else {
            return
        }
        startSearch()
    }

    func updateKeyword(_ text: String) {
        keyword = text
        debounceTask?.cancel()
        guard hasInput else {
            resetForEmptyInput()
            return
        }
        let expected = generation
        debounceTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else {
                return
            }
            await MainActor.run {
                guard let self, !Task.isCancelled, expected == self.generation else {
                    return
                }
                self.startSearch()
            }
        }
    }

    func submitSearch() {
        guard hasInput else {
            return
        }
        debounceTask?.cancel()
        startSearch()
    }

    func cancel() {
        generation += 1
        debounceTask?.cancel()
        searchTask?.cancel()
        searchTask = nil
        phase = hasInput ? .done : .idle
    }

    func retryFailed() {
        guard scope == .wholeBook, !failedChapterIDs.isEmpty else {
            return
        }
        failedSet = Set(failedChapterIDs)
        startSearch(retryingFailed: true)
    }

    private func startSearch(retryingFailed: Bool = false) {
        guard hasInput else {
            return
        }
        generation += 1
        let currentGeneration = generation
        debounceTask?.cancel()
        searchTask?.cancel()
        searchTask = Task { [weak self] in
            await self?.runSearch(generation: currentGeneration, retryingFailed: retryingFailed)
        }
    }

    private func runSearch(generation currentGeneration: Int, retryingFailed: Bool) async {
        if scope == .currentChapter {
            guard currentGeneration == generation, !Task.isCancelled else {
                return
            }
            runCurrentChapterSearch(generation: currentGeneration)
            return
        }
        guard let api else {
            return
        }
        if catalog.isEmpty, let provider = catalogProvider {
            phase = .searching
            let resolved = await provider()
            guard currentGeneration == generation, !Task.isCancelled else {
                return
            }
            catalog = resolved.chapterIDs
            titles = resolved.titles
            catalogProvider = nil
        }
        let targets = retryingFailed ? catalog.filter { failedSet.contains($0) } : catalog
        guard !targets.isEmpty else {
            phase = .done
            return
        }
        phase = .searching
        failedChapterIDs = []
        if !retryingFailed {
            result = BookSearchResult()
        }
        progress = Progress(
            completed: retryingFailed ? result.searchedCount : 0,
            total: catalog.count,
            hits: result.totalHits
        )

        var outcomes: [BookSearchEngine.ChapterOutcome] = []
        if !retryingFailed {
            outcomes = await loadCachedOutcomes(targets: targets)
        }
        await publish(outcomes: outcomes, total: catalog.count)

        let missing = targets.filter { chapterID in
            !outcomes.contains { $0.chapterID == chapterID }
        }
        var iterator = missing.makeIterator()
        var pendingSpawned = 0
        let gate = ConcurrencyGate(limit: BookSearchEngine.maxConcurrentLoads)
        await withTaskGroup(of: BookSearchEngine.ChapterOutcome?.self) { group in
            while pendingSpawned < BookSearchEngine.maxConcurrentLoads, let chapterID = iterator.next() {
                pendingSpawned += 1
                group.addTask { [weak self] in
                    await self?.loadRemoteOutcome(
                        api: api,
                        chapterID: chapterID,
                        generation: currentGeneration,
                        gate: gate
                    ) ?? nil
                }
            }
            while let outcome = await group.next() {
                guard let outcome else {
                    continue
                }
                if outcome.failed {
                    appendFailed(outcome.chapterID)
                }
                outcomes.append(outcome)
                pendingSpawned -= 1
                await publish(outcomes: outcomes, total: catalog.count)
                if let next = iterator.next() {
                    pendingSpawned += 1
                    group.addTask { [weak self] in
                        await self?.loadRemoteOutcome(
                            api: api,
                            chapterID: next,
                            generation: currentGeneration,
                            gate: gate
                        ) ?? nil
                    }
                }
            }
        }

        guard currentGeneration == self.generation, !Task.isCancelled else {
            return
        }
        outcomes.sort { lhs, rhs in
            guard let lhsIndex = catalog.firstIndex(of: lhs.chapterID),
                  let rhsIndex = catalog.firstIndex(of: rhs.chapterID) else {
                return lhs.chapterID < rhs.chapterID
            }
            return lhsIndex < rhsIndex
        }
        let grouped = BookSearchEngine.group(outcomes)
        if retryingFailed {
            result = Self.merge(previous: result, retried: grouped)
        } else {
            result = grouped
        }
        finishSearch(searched: result.searchedCount)
    }

    private func runCurrentChapterSearch(generation currentGeneration: Int) {
        guard currentGeneration == generation else {
            return
        }
        guard let document = currentDocument, let chapterID = currentChapterID else {
            result = BookSearchResult()
            progress = Progress(completed: 0, total: 0, hits: 0)
            phase = .done
            return
        }
        let title = currentChapterTitle.isEmpty ? document.title : currentChapterTitle
        let hits = BookSearchEngine.search(
            keyword: trimmedKeyword,
            chapterID: chapterID,
            chapterTitle: title,
            document: document
        )
        result = BookSearchResult(
            hitsByChapter: [
                BookSearchChapterGroup(chapterID: chapterID, chapterTitle: title, hits: hits)
            ],
            searchedCount: 1,
            skippedLockedCount: 0,
            failedCount: 0
        )
        progress = Progress(completed: 1, total: 1, hits: hits.count)
        phase = .done
    }

    private func loadCachedOutcomes(targets: [Int]) async -> [BookSearchEngine.ChapterOutcome] {
        guard let chapterCache else {
            return []
        }
        var outcomes: [BookSearchEngine.ChapterOutcome] = []
        for chapterID in targets {
            guard let cached = try? await chapterCache.chapter(bookID: bookID, chapterID: chapterID),
                  !cached.isExpired else {
                continue
            }
            let title = cached.detail.title.isEmpty ? (titles[chapterID] ?? "") : cached.detail.title
            documents[chapterID] = cached.document
            let hits = BookSearchEngine.search(
                keyword: trimmedKeyword,
                chapterID: chapterID,
                chapterTitle: title,
                document: cached.document
            )
            outcomes.append(
                BookSearchEngine.ChapterOutcome(
                    chapterID: chapterID,
                    chapterTitle: title,
                    hits: hits,
                    skippedLocked: !cached.detail.access.isReadable,
                    failed: false
                )
            )
        }
        return outcomes
    }

    private func loadRemoteOutcome(
        api: any APIClient,
        chapterID: Int,
        generation currentGeneration: Int,
        gate: ConcurrencyGate
    ) async -> BookSearchEngine.ChapterOutcome? {
        await gate.enter()
        guard currentGeneration == generation, !Task.isCancelled else {
            await gate.leave()
            return nil
        }
        let outcome = await fetchOutcome(api: api, chapterID: chapterID)
        await gate.leave()
        guard currentGeneration == generation, !Task.isCancelled else {
            return nil
        }
        return outcome
    }

    private func fetchOutcome(
        api: any APIClient,
        chapterID: Int
    ) async -> BookSearchEngine.ChapterOutcome {
        do {
            let detail = try await api.chapterDetail(bookID: bookID, chapterID: chapterID)
            guard detail.access.isReadable else {
                return BookSearchEngine.ChapterOutcome(
                    chapterID: chapterID,
                    chapterTitle: detail.title,
                    hits: [],
                    skippedLocked: true,
                    failed: false
                )
            }
            let paragraphBookID = detail.bookID != 0 ? detail.bookID : bookID
            let document = try await api.chapterParagraphs(bookID: paragraphBookID, chapterID: chapterID)
            documents[chapterID] = document
            if let chapterCache {
                try? await chapterCache.store(bookID: bookID, detail: detail, document: document)
            }
            return BookSearchEngine.ChapterOutcome(
                chapterID: chapterID,
                chapterTitle: detail.title,
                hits: BookSearchEngine.search(
                    keyword: trimmedKeyword,
                    chapterID: chapterID,
                    chapterTitle: detail.title,
                    document: document
                ),
                skippedLocked: false,
                failed: false
            )
        } catch is CancellationError {
            return BookSearchEngine.ChapterOutcome(
                chapterID: chapterID,
                chapterTitle: titles[chapterID] ?? "",
                hits: [],
                skippedLocked: false,
                failed: true
            )
        } catch {
            return BookSearchEngine.ChapterOutcome(
                chapterID: chapterID,
                chapterTitle: titles[chapterID] ?? "",
                hits: [],
                skippedLocked: false,
                failed: true
            )
        }
    }

    private func appendFailed(_ chapterID: Int) {
        guard !failedChapterIDs.contains(chapterID) else {
            return
        }
        failedChapterIDs.append(chapterID)
    }

    private func publish(outcomes: [BookSearchEngine.ChapterOutcome], total: Int) {
        progress = Progress(
            completed: outcomes.count,
            total: total,
            hits: outcomes.reduce(0) { $0 + $1.hits.count }
        )
    }

    private func finishSearch(searched: Int) {
        if result.totalHits == 0, searched == 0 {
            phase = .allFailed("全部章节加载失败，请检查网络后重试")
        } else {
            phase = .done
        }
        progress = Progress(completed: searched, total: catalog.count, hits: result.totalHits)
    }

    private func resetForEmptyInput() {
        generation += 1
        debounceTask?.cancel()
        searchTask?.cancel()
        searchTask = nil
        phase = .idle
        result = BookSearchResult()
        progress = Progress(completed: 0, total: 0, hits: 0)
        failedChapterIDs = []
        failedSet = []
    }

    private static func merge(previous: BookSearchResult, retried: BookSearchResult) -> BookSearchResult {
        var groups = previous.hitsByChapter
        for replacement in retried.hitsByChapter {
            if let index = groups.firstIndex(where: { $0.chapterID == replacement.chapterID }) {
                groups[index] = replacement
            } else {
                groups.append(replacement)
            }
        }
        return BookSearchResult(
            hitsByChapter: groups,
            searchedCount: previous.searchedCount + retried.searchedCount,
            skippedLockedCount: previous.skippedLockedCount + retried.skippedLockedCount,
            failedCount: retried.failedCount
        )
    }
}
