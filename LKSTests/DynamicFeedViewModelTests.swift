import XCTest
@testable import LKS

@MainActor
final class DynamicFeedViewModelTests: XCTestCase {
    func testInitialLoadUsesMixedTabCachesPageAndMarksRead() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let store = DynamicUnreadStore()
        api.dynamicUnreadResponses = [.success(DynamicUnread(allUnread: 2))]
        await store.refresh(api: api, isLoggedIn: true)
        XCTAssertTrue(store.hasUnread)

        let first = makeDynamic(1, feedTimeText: "2026-12-27 10:00:00")
        let second = makeDynamic(2, feedTimeText: "2026-12-27 09:00:00")
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [first, second], page: 1, hasMore: true, total: 2, nextCursor: "c1"))
        ]
        let viewModel = DynamicFeedViewModel()

        await viewModel.loadIfNeeded(
            api: api,
            cache: cache,
            unreadStore: store,
            isLoggedIn: true
        )

        XCTAssertEqual(api.dynamicFeedCalls, [
            FakeAPIClient.DynamicFeedCall(tab: .mixed, cursor: nil, page: 1, pageSize: 20)
        ])
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1, 2])
        XCTAssertTrue(viewModel.hasMore)
        XCTAssertEqual(api.markDynamicReadCalls, [
            FakeAPIClient.MarkDynamicReadCall(
                tab: .mixed,
                lastReadDynamicID: 1,
                lastReadFeedTime: "2026-12-27 10:00:00"
            )
        ])
        XCTAssertFalse(store.hasUnread)

        let cached = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        XCTAssertEqual(cached?.items.map(\.id), [1, 2])

        let secondViewModel = DynamicFeedViewModel()
        await secondViewModel.loadIfNeeded(
            api: api,
            cache: cache,
            unreadStore: store,
            isLoggedIn: true
        )

        XCTAssertEqual(api.dynamicFeedCalls.count, 1)
        XCTAssertEqual(secondViewModel.items.map(\.id), [1, 2])
        XCTAssertEqual(secondViewModel.phase, .loaded)
    }

    func testGuestDoesNotRequestUnreadOrMarkRead() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let store = DynamicUnreadStore()
        api.dynamicFeedResponses = [.success(DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: false))]
        let viewModel = DynamicFeedViewModel()

        await viewModel.loadIfNeeded(api: api, cache: cache, unreadStore: store, isLoggedIn: false)

        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(api.dynamicUnreadCallCount, 0)
        XCTAssertTrue(api.markDynamicReadCalls.isEmpty)
        XCTAssertFalse(store.hasUnread)
    }

    func testPaginationUsesCursorPageAndDeduplicates() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [makeDynamic(1), makeDynamic(2)], page: 1, hasMore: true, nextCursor: "c1")),
            .success(DynamicPage(items: [makeDynamic(2), makeDynamic(3)], page: 2, hasMore: false))
        ]
        let viewModel = DynamicFeedViewModel()

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.loadNextPage(api: api, cache: cache)

        XCTAssertEqual(api.dynamicFeedCalls, [
            FakeAPIClient.DynamicFeedCall(tab: .mixed, cursor: nil, page: 1, pageSize: 20),
            FakeAPIClient.DynamicFeedCall(tab: .mixed, cursor: "c1", page: 2, pageSize: 20)
        ])
        XCTAssertEqual(viewModel.items.map(\.id), [1, 2, 3])
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertNil(viewModel.nextCursor)
    }

    func testRefreshBypassesCacheReplacesItemsAndInvalidatesStalePages() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: true, nextCursor: "c1")),
            .success(DynamicPage(items: [makeDynamic(2)], page: 2, hasMore: true, nextCursor: "c2")),
            .success(DynamicPage(items: [makeDynamic(3)], page: 1, hasMore: true, nextCursor: "c3"))
        ]
        let viewModel = DynamicFeedViewModel()

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.loadNextPage(api: api, cache: cache)
        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(api.dynamicFeedCalls, [
            FakeAPIClient.DynamicFeedCall(tab: .mixed, cursor: nil, page: 1, pageSize: 20),
            FakeAPIClient.DynamicFeedCall(tab: .mixed, cursor: "c1", page: 2, pageSize: 20),
            FakeAPIClient.DynamicFeedCall(tab: .mixed, cursor: nil, page: 1, pageSize: 20)
        ])
        XCTAssertEqual(viewModel.items.map(\.id), [3])
        XCTAssertEqual(viewModel.nextCursor, "c3")
        let stalePage = await cache.dynamicFeed(for: .mixed, cursor: "c1", page: 2, pageSize: 20)
        XCTAssertNil(stalePage)
        let refreshedPage = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        XCTAssertEqual(refreshedPage?.items.map(\.id), [3])
    }

    func testFreshCacheShortCircuitsNetwork() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        await cache.storeDynamicFeed(
            DynamicPage(items: [makeDynamic(7)], page: 1, hasMore: false),
            for: .mixed,
            cursor: nil,
            page: 1,
            pageSize: 20
        )
        let viewModel = DynamicFeedViewModel()

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertTrue(api.dynamicFeedCalls.isEmpty)
        XCTAssertEqual(viewModel.items.map(\.id), [7])
        XCTAssertEqual(viewModel.phase, .loaded)
    }

    func testExpiredCacheRefetchesFromNetwork() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        await cache.storeDynamicFeed(
            DynamicPage(items: [makeDynamic(9)], page: 1, hasMore: false),
            for: .mixed,
            cursor: nil,
            page: 1,
            pageSize: 20,
            now: Date().addingTimeInterval(-6 * 60)
        )
        api.dynamicFeedResponses = [.success(DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: false))]
        let viewModel = DynamicFeedViewModel()

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(api.dynamicFeedCalls.count, 1)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
    }

    func testSwitchToFollowTabPassesFollowTabAndPreservesTabState() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: false)),
            .success(DynamicPage(items: [makeDynamic(2)], page: 1, hasMore: false))
        ]
        let viewModel = DynamicFeedViewModel()

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.select(.follow, api: api, cache: cache)
        XCTAssertEqual(viewModel.selectedTab, .follow)
        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertEqual(api.dynamicFeedCalls.last, FakeAPIClient.DynamicFeedCall(
            tab: .follow,
            cursor: nil,
            page: 1,
            pageSize: 20
        ))

        await viewModel.select(.mixed, api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(api.dynamicFeedCalls.count, 2)
    }

    func testGuestFollowGateSelectsFollowWithoutNetworkCall() {
        let api = FakeAPIClient()
        let viewModel = DynamicFeedViewModel()

        viewModel.showGuestFollowGate()

        XCTAssertEqual(viewModel.selectedTab, .follow)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertTrue(viewModel.items.isEmpty)
        XCTAssertTrue(api.dynamicFeedCalls.isEmpty)
    }

    func testFailureThenRetryLoadsItems() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicFeedResponses = [
            .failure(APIError.network("offline")),
            .success(DynamicPage(items: [makeDynamic(5)], page: 1, hasMore: false))
        ]
        let viewModel = DynamicFeedViewModel()

        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.items.isEmpty)

        await viewModel.retry(api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [5])
    }

    func testLoadMoreFailureSurfacesErrorAndRetrySucceeds() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: true, nextCursor: "c1")),
            .failure(APIError.network("offline")),
            .success(DynamicPage(items: [makeDynamic(2)], page: 2, hasMore: false))
        ]
        let viewModel = DynamicFeedViewModel()

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.loadNextPage(api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.loadMoreError, "网络连接失败，请检查网络后重试")
        XCTAssertFalse(viewModel.isLoadingMore)
        XCTAssertTrue(viewModel.hasMore)

        await viewModel.retryLoadMore(api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [1, 2])
        XCTAssertNil(viewModel.loadMoreError)
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertEqual(api.dynamicFeedCalls.count, 3)
    }
}
