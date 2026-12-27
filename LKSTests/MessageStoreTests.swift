import XCTest
@testable import LKS

@MainActor
final class MessageStoreTests: XCTestCase {
    func testCacheHonorsThirtySecondTTLAndClears() async {
        let cache = MessageCache()
        let now = Date(timeIntervalSince1970: 1_000_000)
        let summary = MessageSummary(unreadCount: 3, replyCount: 2, mentionCount: 1)
        let key = MessageCacheKey(category: .reply, page: 1, pageSize: 20)
        let page = MessagePage(items: [makeMessage(1, unread: true)], page: 1, hasMore: false, total: 1)

        await cache.storeSummary(summary, now: now)
        await cache.storePage(page, for: key, now: now)

        let freshSummary = await cache.cachedSummary(now: now.addingTimeInterval(29))
        let expiredSummary = await cache.cachedSummary(now: now.addingTimeInterval(31))
        let freshPage = await cache.page(for: key, now: now.addingTimeInterval(29))
        let expiredPage = await cache.page(for: key, now: now.addingTimeInterval(31))

        XCTAssertEqual(freshSummary, summary)
        XCTAssertNil(expiredSummary)
        XCTAssertEqual(freshPage, page)
        XCTAssertNil(expiredPage)

        await cache.storeSummary(summary, now: now)
        await cache.storePage(page, for: key, now: now)
        await cache.clear()
        let clearedSummary = await cache.cachedSummary(now: now)
        let clearedPage = await cache.page(for: key, now: now)
        XCTAssertNil(clearedSummary)
        XCTAssertNil(clearedPage)
    }

    func testCacheMarkAllAndCategoryReadUpdateUnreadFlags() async {
        let cache = MessageCache()
        let key = MessageCacheKey(category: .reply, page: 1, pageSize: 20)
        let page = MessagePage(
            items: [makeMessage(1, category: .reply, unread: true), makeMessage(2, category: .reply, unread: false)],
            page: 1,
            hasMore: false,
            total: 2
        )
        await cache.storeSummary(MessageSummary(unreadCount: 4, replyCount: 2, likeCount: 2))
        await cache.storePage(page, for: key)

        await cache.markCategoryRead(.reply)

        let updatedPage = await cache.page(for: key)
        let updatedSummary = await cache.cachedSummary()
        XCTAssertEqual(updatedPage?.items.map(\.unread), [false, false])
        XCTAssertEqual(updatedSummary, MessageSummary(unreadCount: 2, replyCount: 0, likeCount: 2))

        await cache.markAllRead()
        let allReadPage = await cache.page(for: key)
        let zeroSummary = await cache.cachedSummary()
        XCTAssertEqual(allReadPage?.items.map(\.unread), [false, false])
        XCTAssertEqual(zeroSummary, .zero)
    }

    func testGuestRefreshNeverRequestsAndClearsCache() async {
        let api = FakeAPIClient()
        let cache = MessageCache()
        await cache.storeSummary(MessageSummary(unreadCount: 5, replyCount: 5))
        let store = MessageUnreadStore(cache: cache)

        await store.refresh(api: api, isLoggedIn: false)

        XCTAssertEqual(api.messageSummaryCallCount, 0)
        XCTAssertEqual(store.summary, .zero)
        XCTAssertEqual(store.totalUnread, 0)
        let cached = await cache.cachedSummary()
        XCTAssertNil(cached)
    }

    func testLoggedInRefreshUsesSummaryAndThirtySecondTTLAcrossReload() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 5, replyCount: 2, likeCount: 3))
        ]
        let cache = MessageCache()
        let store = MessageUnreadStore(cache: cache)

        await store.refresh(api: api, isLoggedIn: true)

        XCTAssertEqual(api.messageSummaryCallCount, 1)
        XCTAssertEqual(store.summary.replyCount, 2)
        XCTAssertEqual(store.totalUnread, 5)
        XCTAssertEqual(store.unreadCount(for: .like), 3)
        XCTAssertTrue(store.hasUnread)

        let secondStore = MessageUnreadStore(cache: cache)
        await secondStore.refresh(api: api, isLoggedIn: true)

        XCTAssertEqual(api.messageSummaryCallCount, 1)
        XCTAssertEqual(secondStore.summary.unreadCount, 5)

        await cache.storeSummary(MessageSummary(unreadCount: 99), now: Date().addingTimeInterval(-31))
        api.messageSummaryResponses = [.success(MessageSummary(unreadCount: 8, replyCount: 8))]
        await store.refresh(api: api, isLoggedIn: true)

        XCTAssertEqual(api.messageSummaryCallCount, 2)
        XCTAssertEqual(store.summary.unreadCount, 8)
    }

    func testFailedSummaryRefreshKeepsPreviousSummary() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 3, fanCount: 3)),
            .failure(APIError.network("offline"))
        ]
        let store = MessageUnreadStore(cache: MessageCache())

        await store.refresh(api: api, isLoggedIn: true)
        await store.refresh(api: api, isLoggedIn: true, force: true)

        XCTAssertEqual(store.summary.fanCount, 3)
        XCTAssertEqual(store.totalUnread, 3)
    }

    func testMarkCategoryReadClearsLocalCountAndCallsCategoryEndpoint() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 6, replyCount: 2, likeCount: 4))
        ]
        let store = MessageUnreadStore(cache: MessageCache())
        await store.refresh(api: api, isLoggedIn: true)

        await store.markCategoryRead(.reply, api: api, isLoggedIn: true)

        XCTAssertEqual(store.summary.replyCount, 0)
        XCTAssertEqual(store.summary.likeCount, 4)
        XCTAssertEqual(store.totalUnread, 4)
        XCTAssertEqual(api.markMessagesReadCalls, [.category(.reply)])
    }

    func testMarkAllReadClearsEveryCategoryAndCallsAllEndpoint() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 9, replyCount: 2, mentionCount: 1, likeCount: 3, fanCount: 1, systemCount: 1, dmCount: 1))
        ]
        let store = MessageUnreadStore(cache: MessageCache())
        await store.refresh(api: api, isLoggedIn: true)

        await store.markAllRead(api: api, isLoggedIn: true)

        XCTAssertEqual(store.summary, .zero)
        XCTAssertEqual(store.totalUnread, 0)
        XCTAssertFalse(store.hasUnread)
        XCTAssertEqual(api.markMessagesReadCalls, [.all])
    }

    func testSignOutClearsSummaryAndCache() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [.success(MessageSummary(unreadCount: 4, replyCount: 4))]
        let cache = MessageCache()
        let store = MessageUnreadStore(cache: cache)
        await store.refresh(api: api, isLoggedIn: true)
        XCTAssertTrue(store.hasUnread)

        await store.signOut()

        XCTAssertEqual(store.summary, .zero)
        let cached = await cache.cachedSummary()
        XCTAssertNil(cached)
    }

    func testLogoutLoginAndExpiryClearMessageCache() async throws {
        let cache = MessageCache()
        let keychain = InMemoryKeychainStore()
        try SessionStore(keychain: keychain).save(Self.session)
        let api = FakeAPIClient()
        api.restoreSessionValue = Self.session
        let manager = SessionManager(
            api: api,
            sessionStore: SessionStore(keychain: keychain),
            libraryStore: LibraryStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)),
            cacheCleaner: SessionCacheCleaner(applicationSupportBase: nil, cachesBase: nil),
            messageCache: cache
        )
        await manager.restore()
        await cache.storeSummary(MessageSummary(unreadCount: 2, replyCount: 2))
        await cache.storePage(
            MessagePage(items: [makeMessage(1, unread: true)], page: 1, hasMore: false),
            for: MessageCacheKey(category: .reply, page: 1, pageSize: 20)
        )

        await manager.logout()

        let summaryAfterLogout = await cache.cachedSummary()
        let pageAfterLogout = await cache.page(for: MessageCacheKey(category: .reply, page: 1, pageSize: 20))
        XCTAssertNil(summaryAfterLogout)
        XCTAssertNil(pageAfterLogout)

        api.loginSession = Self.session
        await manager.login(username: "alice", password: "secret")
        await cache.storeSummary(MessageSummary(unreadCount: 3, replyCount: 3))
        await manager.handleSessionExpired()
        let summaryAfterExpiry = await cache.cachedSummary()
        XCTAssertNil(summaryAfterExpiry)
    }

    private static let session = Session(
        uid: 42,
        securityKey: "key-42",
        profile: UserProfile(uid: 42, nickname: "小浮", avatarURL: nil, coinBalance: 100)
    )
}

func makeMessage(
    _ id: Int,
    category: MessageCategory = .reply,
    title: String? = nil,
    content: String? = nil,
    quoteText: String? = nil,
    target: MessageTarget = .none,
    unread: Bool = false,
    replyID: Int? = nil,
    commentID: Int? = nil,
    rootCommentID: Int? = nil,
    paragraphHash: String? = nil,
    bodyVersion: Int? = nil,
    targetType: String? = nil
) -> MessageItem {
    MessageItem(
        id: id,
        category: category,
        title: title ?? "消息 \(id)",
        content: content ?? "内容 \(id)",
        quoteText: quoteText,
        sourceUser: makeAuthor(uid: 7, nickname: "用户7"),
        time: Date(timeIntervalSince1970: 1_766_800_000),
        unread: unread,
        target: target,
        targetType: targetType,
        rawCommentID: commentID,
        rawReplyID: replyID,
        rawRootCommentID: rootCommentID,
        rawParagraphHash: paragraphHash,
        rawBodyVersion: bodyVersion
    )
}
