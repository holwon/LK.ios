import Foundation
import Observation

@MainActor
@Observable
final class DynamicFeedViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    struct FeedState: Equatable {
        var items: [DynamicItem] = []
        var phase: Phase = .idle
        var hasMore = false
        var nextCursor: String?
        var currentPage = 0
        var isLoadingMore = false
        var loadMoreError: String?
        var refreshError: String?
    }

    let pageSize: Int
    private(set) var selectedTab: DynamicFeedTab = .mixed
    private(set) var emojiCatalog: [String: CommentEmoji] = [:]
    private var states: [DynamicFeedTab: FeedState] = [:]
    private var generations: [DynamicFeedTab: Int] = [:]
    private var hasLoadedEmojiCatalog = false

    init(pageSize: Int = 20) {
        self.pageSize = pageSize
    }

    var state: FeedState {
        states[selectedTab] ?? FeedState()
    }

    var items: [DynamicItem] {
        state.items
    }

    var phase: Phase {
        state.phase
    }

    var hasMore: Bool {
        state.hasMore
    }

    var nextCursor: String? {
        state.nextCursor
    }

    var isLoadingMore: Bool {
        state.isLoadingMore
    }

    var loadMoreError: String? {
        state.loadMoreError
    }

    var refreshError: String? {
        state.refreshError
    }

    var mixedFirstItem: DynamicItem? {
        states[.mixed]?.items.first
    }

    func loadIfNeeded(
        api: any APIClient,
        cache: CommunityCache,
        unreadStore: DynamicUnreadStore? = nil,
        isLoggedIn: Bool = false
    ) async {
        guard phase == .idle else {
            return
        }
        await loadFirstPage(tab: selectedTab, api: api, cache: cache, forceRefresh: false)
        if let unreadStore {
            await unreadStore.markOpened(
                api: api,
                isLoggedIn: isLoggedIn,
                tab: .mixed,
                firstItem: mixedFirstItem
            )
        }
    }

    func select(_ tab: DynamicFeedTab, api: any APIClient, cache: CommunityCache) async {
        guard tab != selectedTab else {
            return
        }
        selectedTab = tab
        let targetPhase = states[tab]?.phase ?? .idle
        switch targetPhase {
        case .idle, .failed:
            await loadFirstPage(tab: tab, api: api, cache: cache, forceRefresh: false)
        case .loading, .loaded:
            break
        }
    }

    func showGuestFollowGate() {
        selectedTab = .follow
        states[.follow] = FeedState(phase: .loaded)
    }

    func refresh(api: any APIClient, cache: CommunityCache) async {
        await loadFirstPage(tab: selectedTab, api: api, cache: cache, forceRefresh: true)
    }

    func retry(api: any APIClient, cache: CommunityCache) async {
        await loadFirstPage(
            tab: selectedTab,
            api: api,
            cache: cache,
            forceRefresh: !items.isEmpty
        )
    }

    func loadNextPage(api: any APIClient, cache: CommunityCache) async {
        let tab = selectedTab
        var current = states[tab] ?? FeedState()
        guard !current.isLoadingMore,
              current.hasMore,
              current.phase == .loaded,
              !current.items.isEmpty
        else {
            return
        }
        let generation = generations[tab] ?? 0
        let nextPage = current.currentPage + 1
        let cursor = current.nextCursor
        current.isLoadingMore = true
        current.loadMoreError = nil
        states[tab] = current

        do {
            let page: DynamicPage
            if let cached = await cache.dynamicFeed(
                for: tab,
                cursor: cursor,
                page: nextPage,
                pageSize: pageSize
            ) {
                page = cached
            } else {
                page = try await api.dynamicFeed(tab: tab, cursor: cursor, page: nextPage, pageSize: pageSize)
                await cache.storeDynamicFeed(
                    page,
                    for: tab,
                    cursor: cursor,
                    page: nextPage,
                    pageSize: pageSize
                )
            }
            guard generations[tab] == generation else {
                return
            }
            var updated = states[tab] ?? FeedState()
            updated.items = Self.merge(primary: updated.items, secondary: page.items)
            updated.currentPage = max(page.page, nextPage)
            updated.hasMore = page.hasMore
            updated.nextCursor = page.nextCursor
            updated.isLoadingMore = false
            states[tab] = updated
        } catch APIError.cancelled {
            guard generations[tab] == generation else {
                return
            }
            var updated = states[tab] ?? FeedState()
            updated.isLoadingMore = false
            states[tab] = updated
        } catch {
            guard generations[tab] == generation else {
                return
            }
            var updated = states[tab] ?? FeedState()
            updated.isLoadingMore = false
            updated.loadMoreError = Self.userMessage(for: error)
            states[tab] = updated
        }
    }

    func retryLoadMore(api: any APIClient, cache: CommunityCache) async {
        await loadNextPage(api: api, cache: cache)
    }

    private func loadFirstPage(
        tab: DynamicFeedTab,
        api: any APIClient,
        cache: CommunityCache,
        forceRefresh: Bool
    ) async {
        let generation = (generations[tab] ?? 0) + 1
        generations[tab] = generation
        var current = states[tab] ?? FeedState()
        current.phase = .loading
        current.refreshError = nil
        current.loadMoreError = nil
        current.isLoadingMore = false
        states[tab] = current

        do {
            let page: DynamicPage
            if !forceRefresh,
               let cached = await cache.dynamicFeed(for: tab, cursor: nil, page: 1, pageSize: pageSize) {
                page = cached
            } else {
                if forceRefresh {
                    await cache.invalidateDynamicFeeds(tab: tab)
                }
                page = try await api.dynamicFeed(tab: tab, cursor: nil, page: 1, pageSize: pageSize)
                await cache.storeDynamicFeed(page, for: tab, cursor: nil, page: 1, pageSize: pageSize)
            }
            guard generations[tab] == generation else {
                return
            }
            var updated = states[tab] ?? FeedState()
            updated.items = page.items
            updated.currentPage = 1
            updated.hasMore = page.hasMore
            updated.nextCursor = page.nextCursor
            updated.phase = .loaded
            updated.refreshError = nil
            updated.loadMoreError = nil
            updated.isLoadingMore = false
            states[tab] = updated
            if !hasLoadedEmojiCatalog {
                hasLoadedEmojiCatalog = true
                emojiCatalog = await DynamicEmojiCatalog.load(api: api, cache: cache)
            }
        } catch APIError.cancelled {
            guard generations[tab] == generation else {
                return
            }
            var updated = states[tab] ?? FeedState()
            updated.phase = updated.items.isEmpty ? .idle : .loaded
            states[tab] = updated
        } catch {
            guard generations[tab] == generation else {
                return
            }
            var updated = states[tab] ?? FeedState()
            let message = Self.userMessage(for: error)
            if updated.items.isEmpty {
                updated.phase = .failed(message)
            } else {
                updated.phase = .loaded
                updated.refreshError = message
            }
            states[tab] = updated
        }
    }

    private static func userMessage(for error: Error) -> String {
        if let apiError = error as? APIError {
            return apiError.userMessage
        }
        return "动态加载失败，请稍后重试"
    }

    static func merge(primary: [DynamicItem], secondary: [DynamicItem]) -> [DynamicItem] {
        var seen = Set(primary.map(\.id))
        var merged = primary
        for item in secondary where seen.insert(item.id).inserted {
            merged.append(item)
        }
        return merged
    }
}
