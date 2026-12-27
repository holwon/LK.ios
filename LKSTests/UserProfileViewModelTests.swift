import XCTest
@testable import LKS

@MainActor
final class UserProfileViewModelTests: XCTestCase {
    func testLoadIfNeededLoadsHeaderAndDefaultBooksFromHomeAndUsesCache() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [.success(makeHome(uid: 7, books: [makeBook(1), makeBook(2)], hasMore: true))]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.homePhase, .loaded)
        XCTAssertEqual(viewModel.selectedSegment, .books)
        XCTAssertEqual(viewModel.user?.nickname, "用户7")
        XCTAssertEqual(viewModel.books.map(\.id), [1, 2])
        XCTAssertEqual(viewModel.booksPhase, .loaded)
        XCTAssertTrue(viewModel.booksHasMore)
        XCTAssertEqual(api.publicUserHomeCalls, [FakeAPIClient.UserPageCall(uid: 7, page: 1, pageSize: 20)])

        let second = UserProfileViewModel(uid: 7)
        await second.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(second.books.map(\.id), [1, 2])
        XCTAssertEqual(api.publicUserHomeCalls.count, 1)
    }

    func testHomeFailureSetsFailedPhaseAndRetryRecovers() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .failure(APIError.network("offline")),
            .success(makeHome(uid: 7, books: [makeBook(3)], hasMore: false))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(viewModel.homePhase, .failed("网络连接失败，请检查网络后重试"))

        await viewModel.retry(api: api, cache: cache)
        XCTAssertEqual(viewModel.homePhase, .loaded)
        XCTAssertEqual(viewModel.books.map(\.id), [3])
    }

    func testBooksPaginationAppendsAndKeepsItemsOnFailureWithRetry() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, books: [makeBook(1)], hasMore: true)),
            .failure(APIError.network("断网")),
            .success(makeHome(uid: 7, books: [makeBook(2)], hasMore: false))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7, pageSize: 20)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.loadMoreBooks(api: api, cache: cache)
        XCTAssertEqual(viewModel.books.map(\.id), [1])
        XCTAssertNotNil(viewModel.booksLoadMoreError)
        XCTAssertTrue(viewModel.booksHasMore)

        await viewModel.retryLoadMoreBooks(api: api, cache: cache)
        XCTAssertEqual(viewModel.books.map(\.id), [1, 2])
        XCTAssertNil(viewModel.booksLoadMoreError)
        XCTAssertFalse(viewModel.booksHasMore)
        XCTAssertEqual(api.publicUserHomeCalls.map(\.page), [1, 2, 2])
    }

    func testBookshelfSegmentLoadsLazilyShowsHiddenReasonAndHandlesRetry() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(
                uid: 7,
                books: [],
                hasMore: false,
                bookshelfSummary: PublicBookshelfSummary(visible: false, reason: nil)
            ))
        ]
        api.publicUserBookshelfResponses = [
            .failure(APIError.server(status: 500)),
            .success(PublicBookshelfPage(
                visible: false,
                reason: "对方未公开书架",
                books: [],
                page: 1,
                hasMore: false,
                total: 0
            ))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertTrue(api.publicUserBookshelfCalls.isEmpty)

        await viewModel.selectSegment(.bookshelf, api: api, cache: cache)
        XCTAssertEqual(viewModel.bookshelfPhase, .failed("服务暂时不可用（HTTP 500）"))

        await viewModel.retryBookshelf(api: api, cache: cache)
        XCTAssertEqual(viewModel.bookshelfPhase, .loaded)
        XCTAssertFalse(viewModel.bookshelfVisible)
        XCTAssertEqual(viewModel.bookshelfReason, "对方未公开书架")
        XCTAssertTrue(viewModel.bookshelfBooks.isEmpty)
        XCTAssertEqual(api.publicUserBookshelfCalls.map(\.page), [1, 1])

        await viewModel.loadMoreBookshelf(api: api, cache: cache)
        XCTAssertEqual(api.publicUserBookshelfCalls.count, 2, "不可见书架不应继续分页")
    }

    func testBookshelfVisibleSegmentSupportsPaginationAndCache() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(
                uid: 7,
                books: [],
                hasMore: false,
                bookshelfSummary: PublicBookshelfSummary(visible: true, reason: nil)
            ))
        ]
        api.publicUserBookshelfResponses = [
            .success(PublicBookshelfPage(visible: true, books: [makeBook(10)], page: 1, hasMore: true, total: 2)),
            .success(PublicBookshelfPage(visible: true, books: [makeBook(11)], page: 2, hasMore: false, total: 2))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.selectSegment(.bookshelf, api: api, cache: cache)
        await viewModel.loadMoreBookshelf(api: api, cache: cache)

        XCTAssertEqual(viewModel.bookshelfBooks.map(\.id), [10, 11])
        XCTAssertFalse(viewModel.bookshelfHasMore)
        XCTAssertEqual(api.publicUserBookshelfCalls.map(\.page), [1, 2])

        let cachedVM = UserProfileViewModel(uid: 7)
        await cachedVM.loadIfNeeded(api: api, cache: cache)
        await cachedVM.selectSegment(.bookshelf, api: api, cache: cache)
        await cachedVM.loadMoreBookshelf(api: api, cache: cache)
        XCTAssertEqual(cachedVM.bookshelfBooks.map(\.id), [10, 11])
        XCTAssertEqual(api.publicUserBookshelfCalls.count, 2)
    }

    func testDynamicsSegmentLoadsPagesWithCursorAndUsesCache() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, books: [], hasMore: false))
        ]
        api.userFeedResponses = [
            .success(DynamicPage(
                items: [makeDynamic(101), makeDynamic(102)],
                page: 1,
                hasMore: true,
                nextCursor: "cursor-2"
            )),
            .success(DynamicPage(
                items: [makeDynamic(103)],
                page: 2,
                hasMore: false,
                nextCursor: nil
            ))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.selectSegment(.dynamics, api: api, cache: cache)
        await viewModel.loadMoreDynamics(api: api, cache: cache)

        XCTAssertEqual(viewModel.dynamicsPhase, .loaded)
        XCTAssertEqual(viewModel.dynamics.map(\.id), [101, 102, 103])
        XCTAssertFalse(viewModel.dynamicsHasMore)
        XCTAssertEqual(api.userFeedCalls, [
            FakeAPIClient.UserFeedCall(uid: 7, cursor: nil, page: 1, pageSize: 20),
            FakeAPIClient.UserFeedCall(uid: 7, cursor: "cursor-2", page: 2, pageSize: 20)
        ])

        let cachedVM = UserProfileViewModel(uid: 7)
        await cachedVM.loadIfNeeded(api: api, cache: cache)
        await cachedVM.selectSegment(.dynamics, api: api, cache: cache)
        await cachedVM.loadMoreDynamics(api: api, cache: cache)
        XCTAssertEqual(cachedVM.dynamics.map(\.id), [101, 102, 103])
        XCTAssertEqual(api.userFeedCalls.count, 2)
    }

    func testRefreshBypassesCacheForHeaderAndActiveSegment() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, books: [makeBook(1)], hasMore: false))
        ]
        api.publicUserBookshelfResponses = [
            .success(PublicBookshelfPage(visible: true, books: [makeBook(20)], page: 1, hasMore: false)),
            .success(PublicBookshelfPage(visible: true, books: [makeBook(21)], page: 1, hasMore: false))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.selectSegment(.bookshelf, api: api, cache: cache)

        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, nickname: "新昵称", books: [makeBook(5)], hasMore: false))
        ]
        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(viewModel.user?.nickname, "新昵称")
        XCTAssertEqual(viewModel.books.map(\.id), [5])
        XCTAssertEqual(viewModel.bookshelfBooks.map(\.id), [21])
        XCTAssertEqual(api.publicUserHomeCalls.count, 2)
        XCTAssertEqual(api.publicUserBookshelfCalls.count, 2)

        api.publicUserBookshelfResponses = [
            .failure(APIError.network("断网"))
        ]
        await viewModel.refresh(api: api, cache: cache)
        XCTAssertEqual(viewModel.bookshelfBooks.map(\.id), [21], "刷新失败保留已加载书架内容")
        XCTAssertNotNil(viewModel.bookshelfRefreshError)
    }

    func testRefreshDynamicsFailureSurfacesErrorAndKeepsLoadedItems() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, books: [], hasMore: false))
        ]
        api.userFeedResponses = [
            .success(DynamicPage(items: [makeDynamic(101)], page: 1, hasMore: false, nextCursor: nil)),
            .failure(APIError.timeout),
            .success(DynamicPage(items: [makeDynamic(102)], page: 1, hasMore: false, nextCursor: nil))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.selectSegment(.dynamics, api: api, cache: cache)
        XCTAssertEqual(viewModel.dynamics.map(\.id), [101])

        await viewModel.refresh(api: api, cache: cache)
        XCTAssertEqual(viewModel.dynamics.map(\.id), [101], "刷新失败应保留已加载动态")
        XCTAssertEqual(viewModel.dynamicsRefreshError, APIError.timeout.userMessage)
        XCTAssertEqual(viewModel.dynamicsPhase, .loaded)

        await viewModel.refresh(api: api, cache: cache)
        XCTAssertEqual(viewModel.dynamics.map(\.id), [102])
        XCTAssertNil(viewModel.dynamicsRefreshError)
    }

    func testFollowOptimisticallyUpdatesStateAndFollowerCountAndInvalidatesCache() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, followerCount: 10, followed: false))
        ]
        api.toggleFollowResponses = [.success(UserFollowResult(followed: true, followerCount: 11))]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await cache.storeUserHome(makeHome(uid: 7, followerCount: 10, followed: false), for: 7, booksPage: 1, pageSize: 20)
        await cache.storeFollowPage(FollowPage(users: [], page: 1, hasMore: false), kind: .followers, uid: 99, page: 1, pageSize: 20)

        await viewModel.toggleFollow(isGuest: false, api: api, cache: cache)

        XCTAssertTrue(viewModel.relation.followed)
        XCTAssertEqual(viewModel.user?.followerCount, 11)
        XCTAssertEqual(viewModel.isFollowInFlight, false)
        XCTAssertNil(viewModel.feedbackMessage)
        XCTAssertEqual(api.toggleFollowCalls, [FakeAPIClient.ToggleFollowCall(uid: 7, follow: true)])
        let cachedHome = await cache.userHome(for: 7, booksPage: 1, pageSize: 20)
        let cachedFollowers = await cache.followPage(kind: .followers, uid: 99, page: 1, pageSize: 20)
        XCTAssertNil(cachedHome, "关注后用户主页缓存应失效")
        XCTAssertNil(cachedFollowers, "关注后关注列表缓存应失效")
    }

    func testFollowFailureRollsBackOptimisticState() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, followerCount: 10, followed: false))
        ]
        api.toggleFollowResponses = [.failure(APIError.business(code: 5001, message: "关注失败"))]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleFollow(isGuest: false, api: api, cache: cache)

        XCTAssertFalse(viewModel.relation.followed)
        XCTAssertEqual(viewModel.user?.followerCount, 10)
        XCTAssertEqual(viewModel.feedbackMessage, "关注失败")
    }

    func testUnfollowDecrementsFollowerCount() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, followerCount: 10, followed: true))
        ]
        api.toggleFollowResponses = [.success(UserFollowResult(followed: false, followerCount: nil))]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleFollow(isGuest: false, api: api, cache: cache)

        XCTAssertFalse(viewModel.relation.followed)
        XCTAssertEqual(viewModel.user?.followerCount, 9)
        XCTAssertEqual(api.toggleFollowCalls.first?.follow, false)
    }

    func testGuestFollowOpensLoginGateWithoutCallingAPI() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, followerCount: 10, followed: false))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleFollow(isGuest: true, api: api, cache: cache)

        XCTAssertTrue(viewModel.showsLoginSheet)
        XCTAssertTrue(viewModel.hasPendingFollow)
        XCTAssertTrue(api.toggleFollowCalls.isEmpty)
        XCTAssertFalse(viewModel.relation.followed)

        await viewModel.dismissLogin()
        XCTAssertFalse(viewModel.showsLoginSheet)
        XCTAssertFalse(viewModel.hasPendingFollow)

        await viewModel.toggleFollow(isGuest: true, api: api, cache: cache)
        api.toggleFollowResponses = [.success(UserFollowResult(followed: true, followerCount: 11))]
        await viewModel.resumePendingActionAfterLogin(api: api, cache: cache)
        XCTAssertFalse(viewModel.showsLoginSheet)
        XCTAssertFalse(viewModel.hasPendingFollow)
        XCTAssertEqual(api.toggleFollowCalls.count, 1)
        XCTAssertTrue(viewModel.relation.followed)
    }

    func testSelfRelationDoesNotFollow() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, followerCount: 10, followed: false, isSelf: true, canFollow: false))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleFollow(isGuest: false, api: api, cache: cache)

        XCTAssertTrue(api.toggleFollowCalls.isEmpty)
        XCTAssertFalse(viewModel.canShowFollowButton)
    }

    func testGuestProfileWithServerCanFollowFalseStillShowsFollowButtonAndGatesLogin() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7, canFollow: false))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertTrue(viewModel.canShowFollowButton)

        await viewModel.toggleFollow(isGuest: true, api: api, cache: cache)
        XCTAssertTrue(viewModel.showsLoginSheet)
        XCTAssertTrue(api.toggleFollowCalls.isEmpty)

        await viewModel.dismissLogin()
        await viewModel.toggleFollow(isGuest: false, api: api, cache: cache)
        XCTAssertTrue(api.toggleFollowCalls.isEmpty, "登录后若服务端仍不允许关注则不发写请求")
    }

    func testFollowUnauthorizedKeepsPendingActionAndShowsLogin() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [.success(makeHome(uid: 7, followed: false))]
        api.toggleFollowResponses = [.failure(APIError.unauthorized)]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleFollow(isGuest: false, api: api, cache: cache)

        XCTAssertTrue(viewModel.showsLoginSheet)
        XCTAssertTrue(viewModel.hasPendingFollow)
        XCTAssertFalse(viewModel.relation.followed)
        XCTAssertEqual(viewModel.feedbackMessage, "登录已失效，请重新登录")
    }

    func testGuestDMTapResumesIntoConversationAfterLogin() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeHome(uid: 7)),
            .success(makeHome(uid: 7))
        ]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.handleDMTap(isGuest: true)

        XCTAssertTrue(viewModel.showsLoginSheet)
        XCTAssertTrue(viewModel.hasPendingDM)
        XCTAssertTrue(viewModel.hasPendingLoginAction)

        let opensConversation = await viewModel.resumePendingDMAfterLogin(api: api, cache: cache)

        XCTAssertTrue(opensConversation)
        XCTAssertFalse(viewModel.showsLoginSheet)
        XCTAssertFalse(viewModel.hasPendingDM)
        XCTAssertEqual(api.publicUserHomeCalls.count, 2)
    }

    func testDismissLoginCancelsPendingDM() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [.success(makeHome(uid: 7))]
        let cache = CommunityCache()
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.handleDMTap(isGuest: true)
        viewModel.dismissLogin(isAuthenticated: false)

        XCTAssertFalse(viewModel.showsLoginSheet)
        XCTAssertFalse(viewModel.hasPendingDM)
        let opensConversation = await viewModel.resumePendingDMAfterLogin(api: api, cache: cache)
        XCTAssertFalse(opensConversation)
        XCTAssertEqual(api.publicUserHomeCalls.count, 1)
    }

    private func makeBook(_ id: Int) -> Book {
        Book(
            id: id,
            title: "书 \(id)",
            authorName: "作者",
            summary: "",
            wordCount: 1000,
            volumeCount: 1,
            chapterCount: 10,
            defaultVolumeID: nil,
            defaultChapterID: nil,
            workType: .lightnovel,
            ratingScore: nil,
            tags: [],
            alternateVersions: [],
            volumes: [],
            isCompleted: nil
        )
    }

    private func makeDynamic(_ id: Int) -> DynamicItem {
        DynamicItem(
            id: id,
            author: CommentAuthor(
                uid: 7,
                nickname: "用户7",
                avatarURL: nil,
                levelName: nil,
                level: nil,
                medals: [],
                followed: false,
                canDM: false,
                dmDisabledReason: nil
            ),
            content: "动态 \(id)"
        )
    }

    private func makeHome(
        uid: Int,
        nickname: String? = nil,
        books: [Book] = [],
        hasMore: Bool = false,
        bookshelfSummary: PublicBookshelfSummary? = nil,
        followerCount: Int = 10,
        followed: Bool = false,
        isSelf: Bool = false,
        canFollow: Bool = true
    ) -> PublicUserPage {
        PublicUserPage(
            user: PublicUser(
                uid: uid,
                nickname: nickname ?? "用户\(uid)",
                followerCount: followerCount,
                followingCount: 5
            ),
            relation: PublicUserRelation(
                followed: followed,
                isSelf: isSelf,
                canFollow: canFollow,
                canDM: true,
                dmDisabledReason: nil,
                blocked: false
            ),
            books: books,
            booksPage: 1,
            booksHasMore: hasMore,
            booksTotal: books.count,
            bookshelfSummary: bookshelfSummary
        )
    }
}
