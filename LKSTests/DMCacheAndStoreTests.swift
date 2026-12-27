import XCTest
@testable import LKS

@MainActor
final class DMCacheAndStoreTests: XCTestCase {
    func testMessageCacheStoresDMEntriesWithTTLAccountKeyAndClears() async {
        let cache = MessageCache()
        let now = Date(timeIntervalSince1970: 2_000_000)
        let peer = makeAuthor(uid: 7, nickname: "星野")
        let conversation = DMConversation(
            conversationID: 501,
            peerUID: 7,
            peer: peer,
            lastMessage: "你好",
            unreadCount: 2,
            time: now
        )
        let conversationPage = DMPage(items: [conversation], page: 1, hasMore: true, total: 4)
        let message = DMMessage(id: 901, senderUID: 7, content: "你好", isMine: false)
        let messagePage = DMMessagePage(items: [message], page: 1, hasMore: false, total: 1)

        await cache.storeDMConversationPage(conversationPage, accountUID: 42, page: 1, pageSize: 20, now: now)
        await cache.storeDMMessagePage(messagePage, accountUID: 42, peerUID: 7, page: 1, pageSize: 20, now: now)

        let freshConversations = await cache.dmConversationPage(
            accountUID: 42,
            page: 1,
            pageSize: 20,
            now: now.addingTimeInterval(29)
        )
        let expiredConversations = await cache.dmConversationPage(
            accountUID: 42,
            page: 1,
            pageSize: 20,
            now: now.addingTimeInterval(31)
        )
        let otherAccountConversations = await cache.dmConversationPage(
            accountUID: 43,
            page: 1,
            pageSize: 20,
            now: now
        )
        XCTAssertEqual(freshConversations, conversationPage)
        XCTAssertNil(expiredConversations)
        XCTAssertNil(otherAccountConversations)

        let freshMessages = await cache.dmMessagePage(
            accountUID: 42,
            peerUID: 7,
            page: 1,
            pageSize: 20,
            now: now.addingTimeInterval(29)
        )
        let expiredMessages = await cache.dmMessagePage(
            accountUID: 42,
            peerUID: 7,
            page: 1,
            pageSize: 20,
            now: now.addingTimeInterval(31)
        )
        let otherPeerMessages = await cache.dmMessagePage(
            accountUID: 42,
            peerUID: 8,
            page: 1,
            pageSize: 20,
            now: now
        )
        let otherAccountMessages = await cache.dmMessagePage(
            accountUID: 43,
            peerUID: 7,
            page: 1,
            pageSize: 20,
            now: now
        )
        XCTAssertEqual(freshMessages, messagePage)
        XCTAssertNil(expiredMessages)
        XCTAssertNil(otherPeerMessages)
        XCTAssertNil(otherAccountMessages)

        await cache.storeDMConversationPage(conversationPage, accountUID: 42, page: 1, pageSize: 20, now: now)
        await cache.storeDMMessagePage(messagePage, accountUID: 42, peerUID: 7, page: 1, pageSize: 20, now: now)
        await cache.markCategoryRead(.dm)
        let readConversationPage = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20, now: now)
        XCTAssertEqual(readConversationPage?.items.first?.unreadCount, 0)
        XCTAssertEqual(readConversationPage?.items.first?.lastMessage, "你好")
        let messagesAfterDMRead = await cache.dmMessagePage(accountUID: 42, peerUID: 7, page: 1, pageSize: 20, now: now)
        XCTAssertEqual(messagesAfterDMRead, messagePage)

        await cache.invalidateDMMessagePages(accountUID: 42, peerUID: 7)
        let invalidatedMessages = await cache.dmMessagePage(accountUID: 42, peerUID: 7, page: 1, pageSize: 20, now: now)
        XCTAssertNil(invalidatedMessages)
        let conversationsStillCached = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20, now: now)
        XCTAssertNotNil(conversationsStillCached)

        await cache.invalidateDMConversationPages(accountUID: 42)
        let invalidatedConversations = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20, now: now)
        XCTAssertNil(invalidatedConversations)

        await cache.storeDMConversationPage(conversationPage, accountUID: 42, page: 1, pageSize: 20, now: now)
        await cache.storeDMMessagePage(messagePage, accountUID: 42, peerUID: 7, page: 1, pageSize: 20, now: now)
        await cache.clear()
        let clearedConversations = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20, now: now)
        let clearedMessages = await cache.dmMessagePage(accountUID: 42, peerUID: 7, page: 1, pageSize: 20, now: now)
        XCTAssertNil(clearedConversations)
        XCTAssertNil(clearedMessages)
    }

    func testMessageUnreadStoreMarksDMReadViaDMEndpointAndClearsBadges() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 5, replyCount: 2, dmCount: 3))
        ]
        let cache = MessageCache()
        let store = MessageUnreadStore(cache: cache)
        await store.refresh(api: api, isLoggedIn: true)
        XCTAssertEqual(store.unreadCount(for: .dm), 3)
        XCTAssertEqual(store.totalUnread, 5)

        let conversation = DMConversation(conversationID: 501, peerUID: 7, unreadCount: 3)
        await cache.storeDMConversationPage(
            DMPage(items: [conversation], page: 1, hasMore: false, total: 1),
            accountUID: 42,
            page: 1,
            pageSize: 20
        )

        await store.markCategoryRead(.dm, api: api, isLoggedIn: true)

        XCTAssertEqual(api.markDMReadCallCount, 1)
        XCTAssertTrue(api.markMessagesReadCalls.isEmpty)
        XCTAssertEqual(store.unreadCount(for: .dm), 0)
        XCTAssertEqual(store.unreadCount(for: .reply), 2)
        XCTAssertEqual(store.totalUnread, 2)
        let cachedSummary = await cache.cachedSummary()
        XCTAssertEqual(cachedSummary?.dmCount, 0)
        XCTAssertEqual(cachedSummary?.replyCount, 2)
        let cachedConversation = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20)
        XCTAssertEqual(cachedConversation?.items.first?.unreadCount, 0)
    }

    func testGuestMarkDMReadDoesNotCallEndpoint() async {
        let api = FakeAPIClient()
        let store = MessageUnreadStore(cache: MessageCache())

        await store.markCategoryRead(.dm, api: api, isLoggedIn: false)

        XCTAssertEqual(api.markDMReadCallCount, 0)
        XCTAssertEqual(store.totalUnread, 0)
    }

    func testMarkAllReadCallsBothMessageAndDMMarkRead() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 6, replyCount: 2, dmCount: 4))
        ]
        let cache = MessageCache()
        let store = MessageUnreadStore(cache: cache)
        await store.refresh(api: api, isLoggedIn: true)
        await cache.storeDMConversationPage(
            DMPage(
                items: [DMConversation(conversationID: 501, peerUID: 7, unreadCount: 4)],
                page: 1,
                hasMore: false,
                total: 1
            ),
            accountUID: 42,
            page: 1,
            pageSize: 20
        )

        await store.markAllRead(api: api, isLoggedIn: true)

        XCTAssertEqual(api.markMessagesReadCalls, [.all])
        XCTAssertEqual(api.markDMReadCallCount, 1)
        XCTAssertEqual(store.summary, .zero)
        let cachedConversation = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20)
        XCTAssertEqual(cachedConversation?.items.first?.unreadCount, 0)
    }

    func testLogoutLoginAndExpiryClearDMCacheEntries() async throws {
        let cache = MessageCache()
        let keychain = InMemoryKeychainStore()
        let session = Session(
            uid: 42,
            securityKey: "key-42",
            profile: UserProfile(uid: 42, nickname: "小浮", avatarURL: nil, coinBalance: 100)
        )
        try SessionStore(keychain: keychain).save(session)
        let api = FakeAPIClient()
        api.restoreSessionValue = session
        api.loginSession = session
        let manager = SessionManager(
            api: api,
            sessionStore: SessionStore(keychain: keychain),
            libraryStore: LibraryStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)),
            cacheCleaner: SessionCacheCleaner(applicationSupportBase: nil, cachesBase: nil),
            messageCache: cache
        )
        await manager.restore()
        let conversationPage = DMPage(
            items: [DMConversation(conversationID: 501, peerUID: 7, unreadCount: 1)],
            page: 1,
            hasMore: false,
            total: 1
        )
        let messagePage = DMMessagePage(
            items: [DMMessage(id: 900, senderUID: 7, content: "你好")],
            page: 1,
            hasMore: false,
            total: 1
        )

        await cache.storeDMConversationPage(conversationPage, accountUID: 42, page: 1, pageSize: 20)
        await cache.storeDMMessagePage(messagePage, accountUID: 42, peerUID: 7, page: 1, pageSize: 20)
        await manager.logout()
        let conversationsAfterLogout = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20)
        let messagesAfterLogout = await cache.dmMessagePage(accountUID: 42, peerUID: 7, page: 1, pageSize: 20)
        XCTAssertNil(conversationsAfterLogout)
        XCTAssertNil(messagesAfterLogout)

        await manager.login(username: "alice", password: "secret")
        await cache.storeDMConversationPage(conversationPage, accountUID: 42, page: 1, pageSize: 20)
        await cache.storeDMMessagePage(messagePage, accountUID: 42, peerUID: 7, page: 1, pageSize: 20)
        await manager.handleSessionExpired()
        let conversationsAfterExpiry = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20)
        let messagesAfterExpiry = await cache.dmMessagePage(accountUID: 42, peerUID: 7, page: 1, pageSize: 20)
        XCTAssertNil(conversationsAfterExpiry)
        XCTAssertNil(messagesAfterExpiry)
    }
}
