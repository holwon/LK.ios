import XCTest
@testable import LKS

@MainActor
final class UserProfileCacheTests: XCTestCase {
    func testUserHomeCacheHitsWithinThirtyMinutesAndExpiresAfter() async {
        let cache = CommunityCache()
        let start = Date(timeIntervalSince1970: 10_000)
        let page = makeHomePage(uid: 7, nickname: "缓存用户")

        await cache.storeUserHome(page, for: 7, booksPage: 1, pageSize: 20, now: start)

        let hit = await cache.userHome(for: 7, booksPage: 1, pageSize: 20, now: start.addingTimeInterval(29 * 60))
        let page2Miss = await cache.userHome(for: 7, booksPage: 2, pageSize: 20, now: start)
        let otherUserMiss = await cache.userHome(for: 8, booksPage: 1, pageSize: 20, now: start)
        let expired = await cache.userHome(for: 7, booksPage: 1, pageSize: 20, now: start.addingTimeInterval(30 * 60 + 1))

        XCTAssertEqual(hit, page)
        XCTAssertNil(page2Miss)
        XCTAssertNil(otherUserMiss)
        XCTAssertNil(expired)
    }

    func testFollowPagesAndBookshelfCacheKeysAndExpiry() async {
        let cache = CommunityCache()
        let start = Date(timeIntervalSince1970: 20_000)
        let followingPage = FollowPage(
            users: [FollowUser(uid: 1, nickname: "关注的人")],
            page: 1,
            hasMore: true,
            total: 2
        )
        let bookshelfPage = PublicBookshelfPage(
            visible: true,
            books: [],
            page: 1,
            hasMore: false,
            total: 0
        )

        await cache.storeFollowPage(followingPage, kind: .following, uid: 7, page: 1, pageSize: 20, now: start)
        await cache.storeUserBookshelf(bookshelfPage, for: 7, page: 1, pageSize: 20, now: start)

        let followingHit = await cache.followPage(kind: .following, uid: 7, page: 1, pageSize: 20, now: start)
        let followersMiss = await cache.followPage(kind: .followers, uid: 7, page: 1, pageSize: 20, now: start)
        let followingPage2Miss = await cache.followPage(kind: .following, uid: 7, page: 2, pageSize: 20, now: start)
        let shelfHit = await cache.userBookshelf(for: 7, page: 1, pageSize: 20, now: start.addingTimeInterval(60))
        let shelfExpired = await cache.userBookshelf(for: 7, page: 1, pageSize: 20, now: start.addingTimeInterval(30 * 60 + 1))

        XCTAssertEqual(followingHit, followingPage)
        XCTAssertNil(followersMiss)
        XCTAssertNil(followingPage2Miss)
        XCTAssertEqual(shelfHit, bookshelfPage)
        XCTAssertNil(shelfExpired)
    }

    func testInvalidateFollowStateClearsTargetHomeAndAllFollowListsOnly() async {
        let cache = CommunityCache()
        let targetHome = makeHomePage(uid: 7, nickname: "目标")
        let otherHome = makeHomePage(uid: 8, nickname: "其他人")
        let followPage = FollowPage(users: [FollowUser(uid: 1, nickname: "甲")], page: 1, hasMore: false)
        let shelfPage = PublicBookshelfPage(visible: true, books: [], page: 1, hasMore: false)

        await cache.storeUserHome(targetHome, for: 7, booksPage: 1, pageSize: 20)
        await cache.storeUserHome(otherHome, for: 8, booksPage: 1, pageSize: 20)
        await cache.storeFollowPage(followPage, kind: .following, uid: 99, page: 1, pageSize: 20)
        await cache.storeFollowPage(followPage, kind: .followers, uid: 7, page: 1, pageSize: 20)
        await cache.storeUserBookshelf(shelfPage, for: 7, page: 1, pageSize: 20)

        await cache.invalidateFollowState(for: 7)

        let targetAfter = await cache.userHome(for: 7, booksPage: 1, pageSize: 20)
        let otherAfter = await cache.userHome(for: 8, booksPage: 1, pageSize: 20)
        let followingAfter = await cache.followPage(kind: .following, uid: 99, page: 1, pageSize: 20)
        let followersAfter = await cache.followPage(kind: .followers, uid: 7, page: 1, pageSize: 20)
        let shelfAfter = await cache.userBookshelf(for: 7, page: 1, pageSize: 20)

        XCTAssertNil(targetAfter)
        XCTAssertEqual(otherAfter, otherHome)
        XCTAssertNil(followingAfter)
        XCTAssertNil(followersAfter)
        XCTAssertEqual(shelfAfter, shelfPage)
    }

    func testClearRemovesAllUserEntriesAlongsideCommentEntries() async {
        let cache = CommunityCache()
        let home = makeHomePage(uid: 7, nickname: "用户")
        let follow = FollowPage(users: [], page: 1, hasMore: false)
        let shelf = PublicBookshelfPage(visible: true, books: [], page: 1, hasMore: false)
        let feed = DynamicPage(items: [], page: 1, hasMore: false)

        await cache.storeUserHome(home, for: 7, booksPage: 1, pageSize: 20)
        await cache.storeFollowPage(follow, kind: .following, uid: 7, page: 1, pageSize: 20)
        await cache.storeUserBookshelf(shelf, for: 7, page: 1, pageSize: 20)
        await cache.storeUserFeed(feed, for: 7, cursor: nil, page: 1, pageSize: 20)

        await cache.clear()

        let homeAfter = await cache.userHome(for: 7, booksPage: 1, pageSize: 20)
        let followAfter = await cache.followPage(kind: .following, uid: 7, page: 1, pageSize: 20)
        let shelfAfter = await cache.userBookshelf(for: 7, page: 1, pageSize: 20)
        let feedAfter = await cache.userFeed(for: 7, cursor: nil, page: 1, pageSize: 20)

        XCTAssertNil(homeAfter)
        XCTAssertNil(followAfter)
        XCTAssertNil(shelfAfter)
        XCTAssertNil(feedAfter)
    }

    func testSessionManagerLogoutAndExpiryClearCachedUserData() async throws {
        let keychain = InMemoryKeychainStore()
        let session = Session(
            uid: 42,
            securityKey: "key-42",
            profile: UserProfile(uid: 42, nickname: "我", avatarURL: nil, coinBalance: 0)
        )
        try SessionStore(keychain: keychain).save(session)

        let cache = CommunityCache()
        let api = FakeAPIClient()
        api.restoreSessionValue = session
        let libraryStore = LibraryStore(
            directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        )
        let manager = SessionManager(
            api: api,
            sessionStore: SessionStore(keychain: keychain),
            libraryStore: libraryStore,
            cacheCleaner: SessionCacheCleaner(applicationSupportBase: nil, cachesBase: nil),
            communityCache: cache
        )
        await manager.restore()

        await cache.storeUserHome(makeHomePage(uid: 7, nickname: "用户"), for: 7, booksPage: 1, pageSize: 20)
        await cache.storeFollowPage(
            FollowPage(users: [], page: 1, hasMore: false),
            kind: .followers,
            uid: 7,
            page: 1,
            pageSize: 20
        )

        await manager.logout()

        let homeAfterLogout = await cache.userHome(for: 7, booksPage: 1, pageSize: 20)
        let followAfterLogout = await cache.followPage(kind: .followers, uid: 7, page: 1, pageSize: 20)
        XCTAssertNil(homeAfterLogout)
        XCTAssertNil(followAfterLogout)

        api.loginSession = session
        await manager.login(username: "alice", password: "secret")

        await cache.storeUserHome(makeHomePage(uid: 7, nickname: "用户"), for: 7, booksPage: 1, pageSize: 20)
        await manager.handleSessionExpired()

        let homeAfterExpire = await cache.userHome(for: 7, booksPage: 1, pageSize: 20)
        XCTAssertNil(homeAfterExpire)
    }

    private func makeHomePage(uid: Int, nickname: String) -> PublicUserPage {
        PublicUserPage(
            user: PublicUser(uid: uid, nickname: nickname),
            relation: PublicUserRelation(followed: false, isSelf: false, canFollow: true),
            books: [],
            booksPage: 1,
            booksHasMore: false,
            booksTotal: 0
        )
    }
}
