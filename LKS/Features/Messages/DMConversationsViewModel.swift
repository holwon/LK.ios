import Foundation
import Observation

@MainActor
@Observable
final class DMConversationsViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    let pageSize: Int
    private(set) var phase: Phase = .idle
    private(set) var items: [DMConversation] = []
    private(set) var page = 0
    private(set) var hasMore = false
    private(set) var total: Int?
    private(set) var isLoadingMore = false
    private(set) var loadMoreErrorMessage: String?
    private(set) var refreshErrorMessage: String?
    private(set) var hasLoaded = false

    private var loadedAccountUID: Int?
    private var generation = 0

    init(pageSize: Int = 20) {
        self.pageSize = pageSize
    }

    var isEmpty: Bool {
        phase == .loaded && items.isEmpty
    }

    func loadIfNeeded(
        accountUID: Int,
        api: any APIClient,
        cache: MessageCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        prepare(accountUID: accountUID)
        guard !hasLoaded, phase != .loading else {
            return
        }
        await load(
            accountUID: accountUID,
            api: api,
            cache: cache,
            forceRefresh: false,
            onUnauthorized: onUnauthorized
        )
    }

    func retry(
        accountUID: Int,
        api: any APIClient,
        cache: MessageCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        prepare(accountUID: accountUID)
        await load(
            accountUID: accountUID,
            api: api,
            cache: cache,
            forceRefresh: false,
            onUnauthorized: onUnauthorized
        )
    }

    func refresh(
        accountUID: Int,
        api: any APIClient,
        cache: MessageCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        prepare(accountUID: accountUID)
        guard hasLoaded else {
            await load(
                accountUID: accountUID,
                api: api,
                cache: cache,
                forceRefresh: true,
                onUnauthorized: onUnauthorized
            )
            return
        }
        let currentGeneration = nextGeneration()
        refreshErrorMessage = nil
        isLoadingMore = false
        do {
            let firstPage = try await fetchPage(
                accountUID: accountUID,
                page: 1,
                api: api,
                cache: cache,
                forceRefresh: true
            )
            guard currentGeneration == generation else {
                return
            }
            applyFirstPage(firstPage)
        } catch APIError.cancelled {
        } catch APIError.unauthorized {
            guard currentGeneration == generation else {
                return
            }
            refreshErrorMessage = APIError.unauthorized.userMessage
            await onUnauthorized()
        } catch let error as APIError {
            guard currentGeneration == generation else {
                return
            }
            refreshErrorMessage = error.userMessage
        } catch {
            guard currentGeneration == generation else {
                return
            }
            refreshErrorMessage = "私信刷新失败，请稍后重试"
        }
    }

    func loadMore(
        accountUID: Int,
        api: any APIClient,
        cache: MessageCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        guard phase == .loaded, hasMore, !isLoadingMore else {
            return
        }
        let nextPage = max(page, 0) + 1
        let currentGeneration = generation
        isLoadingMore = true
        loadMoreErrorMessage = nil
        do {
            let result = try await fetchPage(
                accountUID: accountUID,
                page: nextPage,
                api: api,
                cache: cache,
                forceRefresh: false
            )
            guard currentGeneration == generation else {
                return
            }
            items = Self.merge(primary: items, secondary: result.items)
            page = max(result.page, nextPage)
            hasMore = result.hasMore
            if let total = result.total {
                self.total = total
            }
            isLoadingMore = false
        } catch APIError.cancelled {
            guard currentGeneration == generation else {
                return
            }
            isLoadingMore = false
        } catch APIError.unauthorized {
            guard currentGeneration == generation else {
                return
            }
            isLoadingMore = false
            loadMoreErrorMessage = APIError.unauthorized.userMessage
            await onUnauthorized()
        } catch let error as APIError {
            guard currentGeneration == generation else {
                return
            }
            isLoadingMore = false
            loadMoreErrorMessage = error.userMessage
        } catch {
            guard currentGeneration == generation else {
                return
            }
            isLoadingMore = false
            loadMoreErrorMessage = "加载更多私信失败，请重试"
        }
    }

    func retryLoadMore(
        accountUID: Int,
        api: any APIClient,
        cache: MessageCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        await loadMore(accountUID: accountUID, api: api, cache: cache, onUnauthorized: onUnauthorized)
    }

    func markAllRead() {
        items = items.map { $0.markingRead() }
    }

    func reset() {
        resetContent()
        loadedAccountUID = nil
    }

    private func prepare(accountUID: Int) {
        guard loadedAccountUID != accountUID else {
            return
        }
        resetContent()
        loadedAccountUID = accountUID
    }

    private func resetContent() {
        generation += 1
        phase = .idle
        items = []
        page = 0
        hasMore = false
        total = nil
        isLoadingMore = false
        loadMoreErrorMessage = nil
        refreshErrorMessage = nil
        hasLoaded = false
    }

    private func load(
        accountUID: Int,
        api: any APIClient,
        cache: MessageCache,
        forceRefresh: Bool,
        onUnauthorized: @MainActor () async -> Void
    ) async {
        let currentGeneration = nextGeneration()
        phase = .loading
        do {
            let firstPage = try await fetchPage(
                accountUID: accountUID,
                page: 1,
                api: api,
                cache: cache,
                forceRefresh: forceRefresh
            )
            guard currentGeneration == generation else {
                return
            }
            applyFirstPage(firstPage)
        } catch APIError.cancelled {
        } catch APIError.unauthorized {
            guard currentGeneration == generation else {
                return
            }
            phase = .failed(APIError.unauthorized.userMessage)
            await onUnauthorized()
        } catch let error as APIError {
            guard currentGeneration == generation else {
                return
            }
            phase = .failed(error.userMessage)
        } catch {
            guard currentGeneration == generation else {
                return
            }
            phase = .failed("私信加载失败，请稍后重试")
        }
    }

    private func fetchPage(
        accountUID: Int,
        page: Int,
        api: any APIClient,
        cache: MessageCache,
        forceRefresh: Bool
    ) async throws -> DMPage {
        if !forceRefresh,
           let cached = await cache.dmConversationPage(
            accountUID: accountUID,
            page: page,
            pageSize: pageSize
           ) {
            return cached
        }
        let result = try await api.dmConversations(page: page, pageSize: pageSize)
        await cache.storeDMConversationPage(
            result,
            accountUID: accountUID,
            page: page,
            pageSize: pageSize
        )
        return result
    }

    private func applyFirstPage(_ result: DMPage) {
        items = result.items
        page = result.page
        hasMore = result.hasMore
        total = result.total
        phase = .loaded
        hasLoaded = true
        isLoadingMore = false
        loadMoreErrorMessage = nil
        refreshErrorMessage = nil
    }

    private func nextGeneration() -> Int {
        generation += 1
        return generation
    }

    private static func merge(primary: [DMConversation], secondary: [DMConversation]) -> [DMConversation] {
        var seen = Set(primary.map(\.peerUID))
        var merged = primary
        for item in secondary where seen.insert(item.peerUID).inserted {
            merged.append(item)
        }
        return merged
    }
}
