import Foundation
import Observation

@MainActor
@Observable
final class SearchViewModel {
    var query = ""

    private(set) var taxonomy: SearchTaxonomy?
    private(set) var selectedChannel: TaxonomyItem?
    private(set) var selectedTag: TaxonomyItem?
    private(set) var history: [String] = []
    private(set) var hotSearches: [HotSearchItem] = []
    private(set) var state = BookListState()
    private(set) var activeQuery = ""
    private var hotSearchLoadedAt: Date?

    private let historyStore: SearchHistoryStore
    private let pageSize: Int
    private let debounceInterval: Duration
    private var debounceTask: Task<Void, Never>?
    private var generation = 0

    init(
        historyStore: SearchHistoryStore,
        pageSize: Int = 20,
        debounceInterval: Duration = .milliseconds(300)
    ) {
        self.historyStore = historyStore
        self.pageSize = pageSize
        self.debounceInterval = debounceInterval
    }

    var books: [Book] {
        state.books
    }

    var hasNext: Bool {
        state.hasNext
    }

    var isSearching: Bool {
        state.phase == .loading
    }

    var errorMessage: String? {
        state.errorMessage
    }

    var hasActiveFilters: Bool {
        selectedChannel != nil || selectedTag != nil
    }

    var isShowingNoResults: Bool {
        state.phase == .loaded && state.books.isEmpty && !activeQuery.isEmpty
    }

    var hasHotSearches: Bool {
        !hotSearches.isEmpty
    }

    var isHotSearchFresh: Bool {
        guard !hotSearches.isEmpty, let loadedAt = hotSearchLoadedAt else {
            return false
        }
        return Date().timeIntervalSince(loadedAt) < Self.hotSearchTTL
    }

    func loadTaxonomy(api: any APIClient) async {
        guard taxonomy == nil else {
            return
        }
        taxonomy = try? await api.searchTaxonomy()
    }

    func loadHotSearchIfNeeded(api: any APIClient) async {
        guard !isHotSearchFresh else {
            return
        }
        await refreshHotSearch(api: api)
    }

    func refreshHotSearch(api: any APIClient) async {
        do {
            let items = try await api.hotSearch()
            hotSearches = items
            hotSearchLoadedAt = items.isEmpty ? nil : Date()
        } catch {
            hotSearches = []
            hotSearchLoadedAt = nil
        }
    }

    func loadHistory() async {
        history = (try? await historyStore.terms()) ?? []
    }

    func queryChanged(api: any APIClient) {
        debounceTask?.cancel()
        debounceTask = nil

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            reset()
            return
        }
        if trimmed == activeQuery {
            switch state.phase {
            case .failed, .idle:
                break
            case .loading, .loaded:
                return
            }
        }

        let interval = debounceInterval
        debounceTask = Task { [weak self] in
            try? await Task.sleep(for: interval)
            guard !Task.isCancelled, let self else {
                return
            }
            self.debounceTask = nil
            await self.performSearch(api: api)
        }
    }

    func submit(api: any APIClient) async {
        debounceTask?.cancel()
        debounceTask = nil
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            reset()
            return
        }
        await performSearch(api: api)
    }

    func selectChannel(_ channel: TaxonomyItem?, api: any APIClient) async {
        guard selectedChannel != channel else {
            return
        }
        selectedChannel = channel
        await refilter(api: api)
    }

    func selectTag(_ tag: TaxonomyItem?, api: any APIClient) async {
        guard selectedTag != tag else {
            return
        }
        selectedTag = tag
        await refilter(api: api)
    }

    func clearFilters(api: any APIClient) async {
        selectedChannel = nil
        selectedTag = nil
        await refilter(api: api)
    }

    func selectHistory(_ term: String, api: any APIClient) async {
        query = term
        await submit(api: api)
    }

    func retry(api: any APIClient) async {
        if state.books.isEmpty {
            await performSearch(api: api)
        } else {
            await loadNextPage(api: api)
        }
    }

    func loadNextPage(api: any APIClient) async {
        guard !state.isLoading, state.hasNext, !state.books.isEmpty, !activeQuery.isEmpty else {
            return
        }
        let pageNumber = state.nextPage
        let requestGeneration = generation
        var current = state
        current.startLoading()
        state = current

        do {
            let page = try await api.search(
                query: activeQuery,
                page: pageNumber,
                pageSize: pageSize,
                channelCode: selectedChannel?.id,
                primaryTag: selectedTag?.id
            )
            guard requestGeneration == generation else {
                return
            }
            var updated = state
            updated.apply(page, requestedPage: pageNumber)
            state = updated
        } catch APIError.cancelled {
            guard requestGeneration == generation else {
                return
            }
            var updated = state
            updated.cancelLoading()
            state = updated
        } catch {
            guard requestGeneration == generation else {
                return
            }
            var updated = state
            updated.fail(userMessage(for: error))
            state = updated
        }
    }

    func deleteHistory(_ term: String) async {
        let remaining = history.filter { $0 != term }
        try? await historyStore.clear()
        for item in remaining.reversed() {
            try? await historyStore.add(item)
        }
        await loadHistory()
    }

    func clearHistory() async {
        try? await historyStore.clear()
        history = []
    }

    private static let hotSearchTTL: TimeInterval = 10 * 60

    private func refilter(api: any APIClient) async {
        guard !activeQuery.isEmpty else {
            return
        }
        await performSearch(api: api)
    }

    private func reset() {
        debounceTask?.cancel()
        debounceTask = nil
        generation += 1
        activeQuery = ""
        state = BookListState()
    }

    private func performSearch(api: any APIClient) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            reset()
            return
        }

        generation += 1
        let requestGeneration = generation
        activeQuery = trimmed

        var current = BookListState()
        current.startLoading()
        state = current

        do {
            let page = try await api.search(
                query: trimmed,
                page: 1,
                pageSize: pageSize,
                channelCode: selectedChannel?.id,
                primaryTag: selectedTag?.id
            )
            guard requestGeneration == generation else {
                return
            }
            var updated = state
            updated.replace(with: page, requestedPage: 1)
            state = updated
            try? await historyStore.add(trimmed)
            await loadHistory()
        } catch APIError.cancelled {
            guard requestGeneration == generation else {
                return
            }
            var updated = state
            updated.cancelLoading()
            state = updated
        } catch {
            guard requestGeneration == generation else {
                return
            }
            var updated = state
            updated.fail(userMessage(for: error))
            state = updated
        }
    }
}
