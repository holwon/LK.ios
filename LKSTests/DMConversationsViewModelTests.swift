import XCTest
@testable import LKS

@MainActor
final class DMConversationsViewModelTests: XCTestCase {
    func testLoadUsesCachePaginationAndRefreshBypassesCache() async {
        let api = FakeAPIClient()
        api.dmConversationResponses = [
            .success(DMPage(items: [makeConversation(peerUID: 7, unread: 2)], page: 1, hasMore: true, total: 2)),
            .success(DMPage(items: [makeConversation(peerUID: 8, lastMessage: "第二条")], page: 2, hasMore: false, total: 2)),
            .success(DMPage(items: [makeConversation(peerUID: 7, lastMessage: "刷新后")], page: 1, hasMore: false, total: 1))
        ]
        let cache = MessageCache()
        let viewModel = DMConversationsViewModel(pageSize: 20)

        await viewModel.loadIfNeeded(accountUID: 42, api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.peerUID), [7])
        XCTAssertEqual(viewModel.items.first?.unreadCount, 2)
        XCTAssertTrue(viewModel.hasMore)
        XCTAssertEqual(api.dmConversationCalls, [FakeAPIClient.DMConversationCall(page: 1, pageSize: 20)])

        let cached = DMConversationsViewModel(pageSize: 20)
        await cached.loadIfNeeded(accountUID: 42, api: api, cache: cache)
        XCTAssertEqual(cached.items.map(\.peerUID), [7])
        XCTAssertEqual(api.dmConversationCalls.count, 1, "30 秒内同一账号应命中内存缓存")

        await cached.loadMore(accountUID: 42, api: api, cache: cache)
        XCTAssertEqual(cached.items.map(\.peerUID), [7, 8])
        XCTAssertFalse(cached.hasMore)
        XCTAssertEqual(api.dmConversationCalls.map(\.page), [1, 2])

        await cached.refresh(accountUID: 42, api: api, cache: cache)
        XCTAssertEqual(cached.items.map(\.peerUID), [7])
        XCTAssertEqual(cached.items.first?.lastMessage, "刷新后")
        XCTAssertEqual(api.dmConversationCalls.map(\.page), [1, 2, 1])
    }

    func testInitialFailureLoadMoreFailureAndRetry() async {
        let api = FakeAPIClient()
        api.dmConversationResponses = [
            .failure(APIError.network("断网")),
            .success(DMPage(items: [makeConversation(peerUID: 7)], page: 1, hasMore: true, total: 2)),
            .failure(APIError.server(status: 500)),
            .success(DMPage(items: [makeConversation(peerUID: 8)], page: 2, hasMore: false, total: 2))
        ]
        let cache = MessageCache()
        let viewModel = DMConversationsViewModel()

        await viewModel.loadIfNeeded(accountUID: 42, api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.items.isEmpty)

        await viewModel.retry(accountUID: 42, api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.peerUID), [7])

        await viewModel.loadMore(accountUID: 42, api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.peerUID), [7])
        XCTAssertEqual(viewModel.loadMoreErrorMessage, "服务暂时不可用（HTTP 500）")
        XCTAssertFalse(viewModel.isLoadingMore)
        XCTAssertTrue(viewModel.hasMore)

        await viewModel.retryLoadMore(accountUID: 42, api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.peerUID), [7, 8])
        XCTAssertNil(viewModel.loadMoreErrorMessage)
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertEqual(api.dmConversationCalls.map(\.page), [1, 1, 2, 2])
    }

    func testAccountSwitchResetsLocalListAndCacheIsIsolated() async {
        let api = FakeAPIClient()
        api.dmConversationResponses = [
            .success(DMPage(items: [makeConversation(peerUID: 7)], page: 1, hasMore: false, total: 1)),
            .success(DMPage(items: [makeConversation(peerUID: 9)], page: 1, hasMore: false, total: 1))
        ]
        let cache = MessageCache()
        let viewModel = DMConversationsViewModel()

        await viewModel.loadIfNeeded(accountUID: 42, api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.peerUID), [7])

        await viewModel.loadIfNeeded(accountUID: 43, api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.peerUID), [9], "切换账号后不应保留上一个账号的私信会话")
        XCTAssertEqual(api.dmConversationCalls.count, 2)
        let account42Cached = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20)
        let account43Cached = await cache.dmConversationPage(accountUID: 43, page: 1, pageSize: 20)
        XCTAssertEqual(account42Cached?.items.map(\.peerUID), [7])
        XCTAssertEqual(account43Cached?.items.map(\.peerUID), [9])
    }

    func testEmptyListAndMarkAllReadLocally() async {
        let api = FakeAPIClient()
        api.dmConversationResponses = [
            .success(DMPage(items: [makeConversation(peerUID: 7, unread: 3)], page: 1, hasMore: false, total: 1)),
            .success(DMPage(items: [], page: 1, hasMore: false, total: 0))
        ]
        let cache = MessageCache()
        let viewModel = DMConversationsViewModel()
        await viewModel.loadIfNeeded(accountUID: 42, api: api, cache: cache)
        XCTAssertFalse(viewModel.isEmpty)

        viewModel.markAllRead()
        XCTAssertEqual(viewModel.items.first?.unreadCount, 0)

        let empty = DMConversationsViewModel()
        await empty.loadIfNeeded(accountUID: 99, api: api, cache: cache)
        XCTAssertTrue(empty.isEmpty)
    }
}

func makeConversation(
    conversationID: Int? = nil,
    peerUID: Int,
    lastMessage: String = "你好",
    unread: Int = 0,
    canSend: Bool = true
) -> DMConversation {
    DMConversation(
        conversationID: conversationID ?? (500 + peerUID),
        peerUID: peerUID,
        peer: makeAuthor(uid: peerUID, nickname: "用户\(peerUID)"),
        canSend: canSend,
        lastMessage: lastMessage,
        unreadCount: unread,
        time: Date(timeIntervalSince1970: 1_766_800_000)
    )
}
