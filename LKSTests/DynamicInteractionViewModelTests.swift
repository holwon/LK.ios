import XCTest
@testable import LKS

@MainActor
final class DynamicInteractionViewModelTests: XCTestCase {
    func testFeedLikeTogglesSendsParamsUpdatesCountAndInvalidatesCaches() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let initial = makeDynamic(1, likeCount: 2, favoriteCount: 1, liked: false, favorited: false)
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [initial], page: 1, hasMore: false, total: 1))
        ]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)
        await cache.storeDynamicDetail(initial)
        await cache.storeDynamicCommentPage(
            DynamicCommentPage(items: [makeDynamicComment(10)]),
            for: DynamicCommentQuery(dynamicID: 1)
        )
        let feedCachedBefore = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        XCTAssertNotNil(feedCachedBefore)

        api.toggleDynamicLikeResponses = [.success(DynamicLikeResult(liked: true, likeCount: 3))]
        await viewModel.toggleLike(dynamicID: 1, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(api.toggleDynamicLikeCalls, [FakeAPIClient.DynamicLikeCall(dynamicID: 1, like: true)])
        XCTAssertEqual(viewModel.item(withID: 1)?.liked, true)
        XCTAssertEqual(viewModel.item(withID: 1)?.likeCount, 3)
        XCTAssertNil(viewModel.interactions.feedbackMessage)
        let feedCachedAfter = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        let detailCachedAfter = await cache.dynamicDetail(for: 1)
        let commentsCachedAfter = await cache.dynamicCommentPage(for: DynamicCommentQuery(dynamicID: 1))
        XCTAssertNil(feedCachedAfter)
        XCTAssertNil(detailCachedAfter)
        XCTAssertNil(commentsCachedAfter)

        api.toggleDynamicLikeResponses = [.success(DynamicLikeResult(liked: false, likeCount: 2))]
        await viewModel.toggleLike(dynamicID: 1, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(api.toggleDynamicLikeCalls.last, FakeAPIClient.DynamicLikeCall(dynamicID: 1, like: false))
        XCTAssertEqual(viewModel.item(withID: 1)?.liked, false)
        XCTAssertEqual(viewModel.item(withID: 1)?.likeCount, 2)
    }

    func testFeedFavoriteTogglesOptimisticallyRollsBackAndShowsFeedback() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let initial = makeDynamic(1, favoriteCount: 1, favorited: false)
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [initial], page: 1, hasMore: false, total: 1))
        ]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)

        api.toggleDynamicFavoriteResponses = [.failure(APIError.timeout)]
        await viewModel.toggleFavorite(dynamicID: 1, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(api.toggleDynamicFavoriteCalls, [
            FakeAPIClient.DynamicFavoriteCall(dynamicID: 1, favorite: true)
        ])
        XCTAssertEqual(viewModel.item(withID: 1)?.favorited, false)
        XCTAssertEqual(viewModel.item(withID: 1)?.favoriteCount, 1)
        XCTAssertEqual(viewModel.interactions.feedbackMessage, "请求超时，请稍后重试")

        api.toggleDynamicFavoriteResponses = [
            .success(DynamicFavoriteResult(favorited: true, favoriteCount: 2))
        ]
        await viewModel.toggleFavorite(dynamicID: 1, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(viewModel.item(withID: 1)?.favorited, true)
        XCTAssertEqual(viewModel.item(withID: 1)?.favoriteCount, 2)
        XCTAssertNil(viewModel.interactions.feedbackMessage)
    }

    func testFeedGuestLikeRequestsLoginAndResumesAfterLogin() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let initial = makeDynamic(1, likeCount: 2, liked: false)
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [initial], page: 1, hasMore: false, total: 1))
        ]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleLike(dynamicID: 1, isGuest: true, api: api, cache: cache)

        XCTAssertTrue(viewModel.interactions.showsLoginSheet)
        XCTAssertEqual(viewModel.interactions.pendingAction, .like(dynamicID: 1))
        XCTAssertTrue(api.toggleDynamicLikeCalls.isEmpty)
        XCTAssertEqual(viewModel.item(withID: 1)?.liked, false)

        viewModel.interactions.dismissLogin(isAuthenticated: false)
        XCTAssertFalse(viewModel.interactions.showsLoginSheet)
        XCTAssertNil(viewModel.interactions.pendingAction)

        await viewModel.toggleLike(dynamicID: 1, isGuest: true, api: api, cache: cache)
        viewModel.interactions.dismissLogin(isAuthenticated: true)
        XCTAssertEqual(viewModel.interactions.pendingAction, .like(dynamicID: 1))

        api.toggleDynamicLikeResponses = [.success(DynamicLikeResult(liked: true, likeCount: 3))]
        await viewModel.resumePendingInteraction(isGuest: false, api: api, cache: cache)

        XCTAssertEqual(api.toggleDynamicLikeCalls, [FakeAPIClient.DynamicLikeCall(dynamicID: 1, like: true)])
        XCTAssertEqual(viewModel.item(withID: 1)?.liked, true)
        XCTAssertEqual(viewModel.item(withID: 1)?.likeCount, 3)
        XCTAssertNil(viewModel.interactions.pendingAction)
    }

    func testFeedLikeUnauthorizedRollsBackShowsLoginAndResumes() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let initial = makeDynamic(1, likeCount: 4, liked: false)
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [initial], page: 1, hasMore: false, total: 1))
        ]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)
        api.toggleDynamicLikeResponses = [
            .failure(APIError.unauthorized),
            .success(DynamicLikeResult(liked: true, likeCount: 5))
        ]

        await viewModel.toggleLike(dynamicID: 1, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(viewModel.item(withID: 1)?.liked, false)
        XCTAssertEqual(viewModel.item(withID: 1)?.likeCount, 4)
        XCTAssertTrue(viewModel.interactions.showsLoginSheet)
        XCTAssertEqual(viewModel.interactions.pendingAction, .like(dynamicID: 1))
        XCTAssertEqual(viewModel.interactions.feedbackMessage, "登录已失效，请重新登录")

        await viewModel.resumePendingInteraction(isGuest: false, api: api, cache: cache)

        XCTAssertEqual(viewModel.item(withID: 1)?.liked, true)
        XCTAssertEqual(viewModel.item(withID: 1)?.likeCount, 5)
    }

    func testFeedRefreshIfCacheInvalidatedOnlyRefetchesAfterInvalidation() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [makeDynamic(1, likeCount: 1)], page: 1, hasMore: false)),
            .success(DynamicPage(items: [makeDynamic(1, likeCount: 5)], page: 1, hasMore: false))
        ]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(api.dynamicFeedCalls.count, 1)

        await viewModel.refreshIfCacheInvalidated(api: api, cache: cache)
        XCTAssertEqual(api.dynamicFeedCalls.count, 1)

        await cache.invalidateDynamic(dynamicID: 1)
        await viewModel.refreshIfCacheInvalidated(api: api, cache: cache)

        XCTAssertEqual(api.dynamicFeedCalls.count, 2)
        XCTAssertEqual(viewModel.item(withID: 1)?.likeCount, 5)
    }

    func testFeedRefreshAfterPublishAndRemoveDeletedDynamic() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [makeDynamic(1), makeDynamic(2)], page: 1, hasMore: false)),
            .success(DynamicPage(items: [makeDynamic(9), makeDynamic(1)], page: 1, hasMore: false))
        ]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.refreshAfterPublish(api: api, cache: cache)

        XCTAssertEqual(api.dynamicFeedCalls.count, 2)
        XCTAssertEqual(viewModel.items.map(\.id), [9, 1])

        await cache.storeDynamicDetail(makeDynamic(1))
        await viewModel.handleDynamicDeleted(id: 1, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [9])
        let cached = await cache.dynamicDetail(for: 1)
        XCTAssertNil(cached)
    }

    func testDetailLikeAndFavoriteUpdateItemInvalidateCachesAndExposeReportTarget() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let initial = makeDynamic(5, content: "详情内容", likeCount: 2, commentCount: 3, favoriteCount: 1)
        api.dynamicDetailResponses = [.success(initial)]
        let viewModel = DynamicDetailViewModel(dynamicID: 5)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        await cache.storeDynamicFeed(
            DynamicPage(items: [initial], page: 1, hasMore: false),
            for: .mixed,
            cursor: nil,
            page: 1,
            pageSize: 20
        )
        await cache.storeDynamicCommentPage(
            DynamicCommentPage(items: [makeDynamicComment(10)]),
            for: DynamicCommentQuery(dynamicID: 5)
        )

        api.toggleDynamicLikeResponses = [.success(DynamicLikeResult(liked: true, likeCount: 3))]
        await viewModel.toggleLike(isGuest: false, api: api, cache: cache)
        XCTAssertEqual(viewModel.item?.liked, true)
        XCTAssertEqual(viewModel.item?.likeCount, 3)
        let detailAfterLike = await cache.dynamicDetail(for: 5)
        let feedAfterLike = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        let commentsAfterLike = await cache.dynamicCommentPage(for: DynamicCommentQuery(dynamicID: 5))
        XCTAssertNil(detailAfterLike)
        XCTAssertNil(feedAfterLike)
        XCTAssertNil(commentsAfterLike)

        api.toggleDynamicFavoriteResponses = [
            .success(DynamicFavoriteResult(favorited: true, favoriteCount: 2))
        ]
        await viewModel.toggleFavorite(isGuest: false, api: api, cache: cache)
        XCTAssertEqual(viewModel.item?.favorited, true)
        XCTAssertEqual(viewModel.item?.favoriteCount, 2)

        XCTAssertEqual(
            viewModel.reportTarget(),
            .dynamic(dynamicID: 5, contentSnapshot: "详情内容")
        )
        viewModel.updateCommentCount(7)
        XCTAssertEqual(viewModel.item?.commentCount, 7)
    }

    func testDetailGuestFavoriteRequestsLoginAndResumes() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicDetailResponses = [.success(makeDynamic(5, favoriteCount: 0))]
        let viewModel = DynamicDetailViewModel(dynamicID: 5)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleFavorite(isGuest: true, api: api, cache: cache)
        XCTAssertTrue(viewModel.interactions.showsLoginSheet)
        XCTAssertEqual(viewModel.interactions.pendingAction, .favorite(dynamicID: 5))
        XCTAssertTrue(api.toggleDynamicFavoriteCalls.isEmpty)

        viewModel.interactions.dismissLogin(isAuthenticated: true)
        api.toggleDynamicFavoriteResponses = [
            .success(DynamicFavoriteResult(favorited: true, favoriteCount: 1))
        ]
        await viewModel.resumePendingInteraction(isGuest: false, api: api, cache: cache)

        XCTAssertEqual(viewModel.item?.favorited, true)
        XCTAssertEqual(viewModel.item?.favoriteCount, 1)
        XCTAssertEqual(api.toggleDynamicFavoriteCalls, [
            FakeAPIClient.DynamicFavoriteCall(dynamicID: 5, favorite: true)
        ])
    }
}
