import XCTest
@testable import LKS

@MainActor
final class RatingViewModelTests: XCTestCase {
    func testRatingSheetRequiresStarsAndNonEmptyTextBeforeSubmit() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)

        viewModel.openRating(isGuest: false)

        XCTAssertEqual(viewModel.sheetRoute, .rating)
        XCTAssertFalse(viewModel.canSubmit)
        XCTAssertEqual(viewModel.validationMessage, "请选择星级并填写文字评价")

        await viewModel.submit(api: api, cache: cache)
        XCTAssertTrue(api.publishCommentCalls.isEmpty)
        XCTAssertTrue(viewModel.didAttemptSubmit)

        viewModel.updateSelectedStars(4)
        XCTAssertEqual(viewModel.validationMessage, "请填写文字评价")
        XCTAssertFalse(viewModel.canSubmit)

        viewModel.updateReviewText("   \n ")
        XCTAssertFalse(viewModel.canSubmit)
        await viewModel.submit(api: api, cache: cache)
        XCTAssertTrue(api.publishCommentCalls.isEmpty)

        viewModel.updateReviewText("  非常精彩的一本书  ")
        XCTAssertNil(viewModel.validationMessage)
        XCTAssertTrue(viewModel.canSubmit)
    }

    func testSubmitRatingSendsRatingScopeAndStarsThenClosesSheetAndRefreshes() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(ratingPage(
                items: [rating(id: 1, stars: 4, content: "旧评分")],
                total: 1,
                summary: RatingSummary(
                    average: 4,
                    count: 1,
                    displayable: true,
                    status: "visible",
                    hasRated: false
                ),
                state: RatingState(hasRated: false, ratingStars: 0, commentID: 0)
            )),
            .success(ratingPage(
                items: [
                    rating(id: 2, stars: 5, content: "非常精彩的一本书", isMine: true),
                    rating(id: 1, stars: 4, content: "旧评分")
                ],
                total: 2,
                summary: RatingSummary(
                    average: 4.5,
                    count: 2,
                    displayable: true,
                    status: "visible",
                    hasRated: true,
                    myStars: 5,
                    myCommentID: 2
                ),
                state: RatingState(hasRated: true, ratingStars: 5, commentID: 2)
            ))
        ]
        api.publishCommentResponses = [.success(PublishedComment(commentID: 2))]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        let hotQuery = CommentQuery(scope: .rating, bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        let latestQuery = CommentQuery(scope: .rating, bookID: 1338, page: 1, pageSize: 20, sort: .latest)
        let cachedBefore = await cache.commentPage(for: hotQuery)
        XCTAssertNotNil(cachedBefore)
        await cache.storeCommentPage(
            ratingPage(items: [rating(id: 9, stars: 1, content: "旧最新")]),
            for: latestQuery
        )

        viewModel.openRating(isGuest: false)
        viewModel.updateSelectedStars(5)
        viewModel.updateReviewText("  非常精彩的一本书 \n")
        await viewModel.submit(api: api, cache: cache)

        XCTAssertEqual(api.publishCommentCalls.count, 1)
        let draft = try? XCTUnwrap(api.publishCommentCalls.first)
        XCTAssertEqual(draft?.bookID, 1338)
        XCTAssertEqual(draft?.scope, .rating)
        XCTAssertEqual(draft?.content, "非常精彩的一本书")
        XCTAssertEqual(draft?.ratingStars, 5)
        XCTAssertEqual(draft?.rootCommentID, 0)
        XCTAssertEqual(draft?.replyCommentID, 0)
        XCTAssertEqual(draft?.readDurationSeconds, 0)
        XCTAssertEqual(draft?.mentionUIDs, [])
        XCTAssertNil(draft?.mediaJSON)

        XCTAssertNil(viewModel.sheetRoute)
        XCTAssertTrue(viewModel.hasRated)
        XCTAssertEqual(viewModel.myStars, 5)
        XCTAssertEqual(viewModel.feedbackMessage, "评分已提交")
        XCTAssertEqual(viewModel.items.map(\.id), [2, 1])
        XCTAssertEqual(viewModel.summary?.average, 4.5)
        XCTAssertEqual(viewModel.summary?.count, 2)
        XCTAssertTrue(viewModel.summary?.displayable ?? false)
        XCTAssertEqual(viewModel.summary?.hasRated, true)
        XCTAssertEqual(api.bookCommentsCalls.count, 2)
        XCTAssertEqual(api.bookCommentsCalls.last?.scope, .rating)
        XCTAssertEqual(api.bookCommentsCalls.last?.page, 1)

        let invalidatedLatest = await cache.commentPage(for: latestQuery)
        XCTAssertNil(invalidatedLatest)
        let refreshedHot = await cache.commentPage(for: hotQuery)
        XCTAssertEqual(refreshedHot?.items.map(\.id), [2, 1])
    }

    func testAlreadyRatedStatePreventsDuplicateRating() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(ratingPage(
                items: [rating(id: 11, stars: 4, content: "我的评分", isMine: true)],
                total: 1,
                summary: RatingSummary(
                    average: 4,
                    count: 1,
                    displayable: true,
                    status: "visible",
                    hasRated: true,
                    myStars: 4,
                    myCommentID: 11
                ),
                state: RatingState(hasRated: true, ratingStars: 4, commentID: 11)
            ))
        ]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertTrue(viewModel.hasRated)
        XCTAssertEqual(viewModel.myStars, 4)
        XCTAssertEqual(viewModel.myRatingComment?.content, "我的评分")

        viewModel.openRating(isGuest: false)
        XCTAssertEqual(viewModel.sheetRoute, .rating)
        XCTAssertFalse(viewModel.canSubmit)

        viewModel.updateSelectedStars(5)
        viewModel.updateReviewText("重复评分")
        XCTAssertFalse(viewModel.canSubmit)
        await viewModel.submit(api: api, cache: cache)
        XCTAssertTrue(api.publishCommentCalls.isEmpty)
        XCTAssertTrue(viewModel.hasRated)
    }

    func testDuplicateRatingErrorShowsMessageAndBlocksRetry() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(ratingPage(
                summary: RatingSummary(average: 4, count: 10, displayable: true, status: "visible"),
                state: RatingState(hasRated: false, ratingStars: 0, commentID: 0)
            )),
            .success(ratingPage(
                items: [rating(id: 11, stars: 3, content: "已有评分", isMine: true)],
                total: 1,
                summary: RatingSummary(
                    average: 4,
                    count: 11,
                    displayable: true,
                    status: "visible",
                    hasRated: true,
                    myStars: 3,
                    myCommentID: 11
                ),
                state: RatingState(hasRated: true, ratingStars: 3, commentID: 11)
            ))
        ]
        api.publishCommentResponses = [
            .failure(APIError.business(code: 4001, message: "你已经评分过了"))
        ]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.openRating(isGuest: false)
        viewModel.updateSelectedStars(5)
        viewModel.updateReviewText("再评一次")
        await viewModel.submit(api: api, cache: cache)

        XCTAssertEqual(viewModel.errorMessage, "你已经评分过了")
        XCTAssertTrue(viewModel.hasRated)
        XCTAssertEqual(viewModel.myStars, 3)
        XCTAssertEqual(viewModel.sheetRoute, .rating)
        XCTAssertFalse(viewModel.canSubmit)

        await viewModel.submit(api: api, cache: cache)
        XCTAssertEqual(api.publishCommentCalls.count, 1)
    }

    func testGuestRatingEntryShowsLoginAndResumesAfterLogin() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(ratingPage(state: RatingState(hasRated: false, ratingStars: 0, commentID: 0))),
            .success(ratingPage(state: RatingState(hasRated: false, ratingStars: 0, commentID: 0)))
        ]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)

        viewModel.openRating(isGuest: true)

        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .rate)
        XCTAssertTrue(viewModel.hasPendingAction)
        XCTAssertTrue(api.publishCommentCalls.isEmpty)

        viewModel.setSheetRoute(nil, isAuthenticated: false)
        XCTAssertNil(viewModel.pendingAction)
        XCTAssertNil(viewModel.sheetRoute)

        viewModel.openRating(isGuest: true)
        await viewModel.resumePendingAction(api: api, cache: cache)

        XCTAssertNil(viewModel.pendingAction)
        XCTAssertEqual(viewModel.sheetRoute, .rating)
        XCTAssertEqual(api.bookCommentsCalls.count, 1)
        XCTAssertEqual(api.bookCommentsCalls.first?.scope, .rating)
    }

    func testRatingListLoadSortPaginateCacheAndRefresh() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(ratingPage(
                items: [rating(id: 1, stars: 4, content: "热门")],
                page: 1,
                hasMore: true,
                total: 2,
                summary: RatingSummary(average: 4.5, count: 2, displayable: true, status: "visible")
            )),
            .success(ratingPage(
                items: [rating(id: 2, stars: 5, content: "第二页")],
                page: 2,
                hasMore: false,
                total: 2
            )),
            .success(ratingPage(
                items: [rating(id: 2, stars: 5, content: "最新")],
                page: 1,
                hasMore: false,
                total: 1
            ))
        ]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.sort, .hot)
        XCTAssertTrue(viewModel.hasMore)
        XCTAssertEqual(viewModel.summary?.average, 4.5)
        XCTAssertEqual(api.bookCommentsCalls.count, 1)
        XCTAssertEqual(api.bookCommentsCalls.first?.scope, .rating)
        XCTAssertEqual(api.bookCommentsCalls.first?.bookID, 1338)
        XCTAssertEqual(api.bookCommentsCalls.first?.page, 1)
        XCTAssertEqual(api.bookCommentsCalls.first?.sort, .hot)

        await viewModel.loadMore(api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.id), [1, 2])
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertFalse(viewModel.isLoadingMore)

        await viewModel.selectSort(.latest, api: api, cache: cache)
        XCTAssertEqual(viewModel.sort, .latest)
        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertEqual(api.bookCommentsCalls.map(\.sort), [.hot, .hot, .latest])

        let second = RatingViewModel(bookID: 1338)
        await second.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(second.items.map(\.id), [1])
        XCTAssertEqual(api.bookCommentsCalls.count, 3)

        api.bookCommentsResponses = [
            .success(ratingPage(items: [rating(id: 3, stars: 3, content: "刷新")], total: 1))
        ]
        await viewModel.refresh(api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.id), [3])
        XCTAssertEqual(api.bookCommentsCalls.count, 4)
        XCTAssertEqual(api.bookCommentsCalls.last?.sort, .latest)
        XCTAssertEqual(api.bookCommentsCalls.last?.page, 1)
    }

    func testRatingListFailureShowsFailedPhaseAndRetryRecovers() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .failure(APIError.network("断网")),
            .success(ratingPage(items: [], total: 0))
        ]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.items.isEmpty)

        await viewModel.retry(api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertTrue(viewModel.isEmpty)
        XCTAssertTrue(viewModel.items.isEmpty)
    }

    func testOptimisticSummaryRemainsWhenRefreshAfterRatingFails() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(ratingPage(
                summary: RatingSummary(average: 4, count: 4, displayable: true, status: "visible")
            )),
            .failure(APIError.timeout)
        ]
        api.publishCommentResponses = [.success(PublishedComment(commentID: 99))]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(viewModel.summary?.count, 4)

        viewModel.openRating(isGuest: false)
        viewModel.updateSelectedStars(5)
        viewModel.updateReviewText("很棒")
        await viewModel.submit(api: api, cache: cache)

        XCTAssertTrue(viewModel.hasRated)
        XCTAssertEqual(viewModel.myStars, 5)
        XCTAssertEqual(viewModel.summary?.count, 5)
        XCTAssertEqual(viewModel.summary?.average ?? 0, 4.2, accuracy: 0.001)
        XCTAssertTrue(viewModel.summary?.displayable ?? false)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertNotNil(viewModel.refreshErrorMessage)
    }

    func testDeleteOwnRatingRefreshesRatingStateAndAllowsRatingAgain() async {
        let api = FakeAPIClient()
        let mine = rating(id: 11, stars: 4, content: "我的评分", isMine: true)
        api.bookCommentsResponses = [
            .success(ratingPage(
                items: [mine],
                total: 1,
                summary: RatingSummary(
                    average: 4,
                    count: 1,
                    displayable: true,
                    status: "visible",
                    hasRated: true,
                    myStars: 4,
                    myCommentID: 11
                ),
                state: RatingState(hasRated: true, ratingStars: 4, commentID: 11)
            )),
            .success(ratingPage(
                items: [],
                total: 0,
                summary: RatingSummary(
                    average: nil,
                    count: 0,
                    displayable: false,
                    status: "insufficient_rating_count",
                    hasRated: false
                ),
                state: RatingState(hasRated: false, ratingStars: 0, commentID: 0)
            ))
        ]
        api.deleteCommentResponses = [.success]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertTrue(viewModel.hasRated)

        viewModel.comments.requestDelete(comment: mine, rootCommentID: 0, isGuest: false)
        let request = try? XCTUnwrap(viewModel.comments.deleteRequest)
        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertEqual(
            api.deleteCommentCalls,
            [FakeAPIClient.DeleteCommentCall(bookID: 1338, scope: .rating, commentID: 11, rootCommentID: 0)]
        )
        XCTAssertFalse(viewModel.hasRated)
        XCTAssertNil(viewModel.myStars)
        XCTAssertTrue(viewModel.items.isEmpty)
        XCTAssertEqual(viewModel.summary?.displayable, false)
        XCTAssertEqual(api.bookCommentsCalls.count, 2)
    }

    func testDeleteOwnRatingViaCommandPassedRootIDResetsRatingState() async {
        let api = FakeAPIClient()
        let mine = rating(id: 11, stars: 4, content: "我的评分", isMine: true)
        api.bookCommentsResponses = [
            .success(ratingPage(
                items: [mine],
                total: 1,
                summary: RatingSummary(
                    average: 4,
                    count: 1,
                    displayable: true,
                    status: "visible",
                    hasRated: true,
                    myStars: 4,
                    myCommentID: 11
                ),
                state: RatingState(hasRated: true, ratingStars: 4, commentID: 11)
            )),
            .success(ratingPage(
                items: [],
                total: 0,
                summary: RatingSummary(
                    average: nil,
                    count: 0,
                    displayable: false,
                    status: "insufficient_rating_count",
                    hasRated: false
                ),
                state: RatingState(hasRated: false, ratingStars: 0, commentID: 0)
            ))
        ]
        api.deleteCommentResponses = [.success]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertTrue(viewModel.hasRated)

        viewModel.comments.requestDelete(comment: mine, rootCommentID: mine.id, isGuest: false)
        let request = try? XCTUnwrap(viewModel.comments.deleteRequest)
        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertEqual(
            api.deleteCommentCalls,
            [FakeAPIClient.DeleteCommentCall(bookID: 1338, scope: .rating, commentID: 11, rootCommentID: 0)]
        )
        XCTAssertFalse(viewModel.hasRated)
        XCTAssertNil(viewModel.myStars)
        XCTAssertTrue(viewModel.items.isEmpty)
        XCTAssertEqual(viewModel.summary?.displayable, false)
    }

    func testLikeInRatingListUsesRatingScope() async {
        let api = FakeAPIClient()
        let first = rating(id: 11, stars: 4, content: "评分", likeCount: 0)
        api.bookCommentsResponses = [.success(ratingPage(items: [first], total: 1))]
        api.likeCommentResponses = [.success(CommentLikeResult(liked: true, likeCount: 1))]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.comments.toggleLike(
            comment: viewModel.items[0],
            rootCommentID: 0,
            isGuest: false,
            api: api,
            cache: cache
        )

        XCTAssertEqual(api.likeCommentCalls.first?.scope, .rating)
        XCTAssertEqual(api.likeCommentCalls.first?.commentID, 11)
        XCTAssertEqual(viewModel.items[0].liked, true)
        XCTAssertEqual(viewModel.items[0].likeCount, 1)
    }

    func testNotDisplayableSummaryStaysUnavailable() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(ratingPage(
                summary: RatingSummary(
                    average: nil,
                    count: 0,
                    displayable: false,
                    status: "insufficient_rating_count"
                ),
                state: RatingState(hasRated: false, ratingStars: 0, commentID: 0)
            ))
        ]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.summary?.displayable, false)
        XCTAssertNil(viewModel.summary?.average)
        XCTAssertEqual(viewModel.summary?.status, "insufficient_rating_count")
    }

    func testDeleteOwnRatingWhenRefreshFailsStillAllowsNewRating() async {
        let api = FakeAPIClient()
        let mine = rating(id: 11, stars: 4, content: "我的评分", isMine: true)
        api.bookCommentsResponses = [
            .success(ratingPage(
                items: [mine],
                total: 1,
                summary: RatingSummary(
                    average: 4,
                    count: 1,
                    displayable: true,
                    status: "visible",
                    hasRated: true,
                    myStars: 4,
                    myCommentID: 11
                ),
                state: RatingState(hasRated: true, ratingStars: 4, commentID: 11)
            )),
            .failure(APIError.timeout)
        ]
        api.deleteCommentResponses = [.success]
        api.publishCommentResponses = [.success(PublishedComment(commentID: 55))]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertTrue(viewModel.hasRated)

        viewModel.comments.requestDelete(comment: mine, rootCommentID: 0, isGuest: false)
        let request = try? XCTUnwrap(viewModel.comments.deleteRequest)
        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertFalse(viewModel.hasRated)
        XCTAssertNil(viewModel.myStars)

        viewModel.openRating(isGuest: false)
        viewModel.updateSelectedStars(3)
        viewModel.updateReviewText("重新评分")
        XCTAssertTrue(viewModel.canSubmit)
        await viewModel.submit(api: api, cache: cache)
        XCTAssertEqual(api.publishCommentCalls.last?.ratingStars, 3)
        XCTAssertEqual(api.publishCommentCalls.last?.content, "重新评分")
        XCTAssertTrue(viewModel.hasRated)
        XCTAssertEqual(viewModel.myStars, 3)
    }

    func testReplyToRatingUsesRatingScopeZeroStarsAndUpdatesList() async {
        let api = FakeAPIClient()
        let target = rating(id: 11, stars: 5, content: "写得很好")
        api.bookCommentsResponses = [.success(ratingPage(items: [target], total: 1))]
        api.publishCommentResponses = [.success(PublishedComment(commentID: 501))]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        let viewer = CommentAuthor(
            uid: 42,
            nickname: "我",
            avatarURL: nil,
            levelName: nil,
            level: nil,
            medals: [],
            followed: false,
            canDM: false,
            dmDisabledReason: nil
        )

        viewModel.comments.openReply(to: viewModel.items[0], rootCommentID: 0, isGuest: false)
        XCTAssertEqual(viewModel.comments.sheetRoute, .composer)

        viewModel.comments.updateComposerText("谢谢喜欢")
        await viewModel.comments.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertNil(viewModel.comments.sheetRoute)
        XCTAssertEqual(api.publishCommentCalls.count, 1)
        let draft = try? XCTUnwrap(api.publishCommentCalls.first)
        XCTAssertEqual(draft?.bookID, 1338)
        XCTAssertEqual(draft?.scope, .rating)
        XCTAssertEqual(draft?.rootCommentID, 11)
        XCTAssertEqual(draft?.replyCommentID, 0)
        XCTAssertEqual(draft?.ratingStars, 0)
        XCTAssertEqual(draft?.content, "谢谢喜欢")
        XCTAssertEqual(viewModel.items.first?.replyCount, 1)
        XCTAssertEqual(viewModel.items.first?.replies.map(\.id), [501])
        XCTAssertFalse(viewModel.hasRated)
    }

    func testGuestLikeOnRatingOpensLoginAndResumesLikeAfterLogin() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [.success(ratingPage(items: [rating(id: 11, stars: 4, content: "不错")], total: 1))]
        api.likeCommentResponses = [.success(CommentLikeResult(liked: true, likeCount: 1))]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        let root = viewModel.items[0]

        await viewModel.comments.toggleLike(
            comment: root,
            rootCommentID: 0,
            isGuest: true,
            api: api,
            cache: cache
        )

        XCTAssertEqual(viewModel.comments.sheetRoute, .login)
        XCTAssertTrue(viewModel.comments.hasPendingAction)
        XCTAssertTrue(api.likeCommentCalls.isEmpty)

        await viewModel.comments.resumePendingAction(api: api, cache: cache, author: author())

        XCTAssertNil(viewModel.comments.sheetRoute)
        XCTAssertFalse(viewModel.comments.hasPendingAction)
        XCTAssertEqual(api.likeCommentCalls.first?.scope, .rating)
        XCTAssertEqual(viewModel.items.first?.liked, true)
        XCTAssertEqual(viewModel.items.first?.likeCount, 1)
    }

    func testReportFromRatingListUsesRatingCommentTargetAndGuestGate() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [.success(ratingPage(items: [rating(id: 11, stars: 4, content: "评分正文")], total: 1))]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        let root = viewModel.items[0]

        viewModel.comments.openReport(comment: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.comments.sheetRoute, .login)
        XCTAssertTrue(viewModel.comments.hasPendingAction)

        await viewModel.comments.resumePendingAction(api: api, cache: cache, author: author())

        XCTAssertEqual(
            viewModel.comments.sheetRoute,
            .report(.ratingComment(bookID: 1338, commentID: 11, parentID: 0, contentSnapshot: "评分正文"))
        )
    }

    private func author() -> CommentAuthor {
        CommentAuthor(
            uid: 42, nickname: "我", avatarURL: nil, levelName: nil, level: nil,
            medals: [], followed: false, canDM: false, dmDisabledReason: nil
        )
    }

    func testUnauthorizedSubmitPreservesDraftAndResumesAfterLogin() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(ratingPage()),
            .success(ratingPage(state: RatingState(hasRated: false, ratingStars: 0, commentID: 0))),
            .success(ratingPage(
                items: [rating(id: 8, stars: 5, content: "登录后提交", isMine: true)],
                total: 1,
                summary: RatingSummary(
                    average: 5, count: 1, displayable: true, status: "visible",
                    hasRated: true, myStars: 5, myCommentID: 8
                ),
                state: RatingState(hasRated: true, ratingStars: 5, commentID: 8)
            ))
        ]
        api.publishCommentResponses = [
            .failure(APIError.unauthorized),
            .success(PublishedComment(commentID: 8))
        ]
        let cache = CommunityCache()
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.openRating(isGuest: false)
        viewModel.updateSelectedStars(5)
        viewModel.updateReviewText("登录后提交")
        await viewModel.submit(api: api, cache: cache)

        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.selectedStars, 5)
        XCTAssertEqual(viewModel.reviewText, "登录后提交")
        XCTAssertFalse(viewModel.isSubmitting)

        await viewModel.resumePendingAction(api: api, cache: cache)

        XCTAssertEqual(viewModel.sheetRoute, .rating)
        XCTAssertEqual(viewModel.selectedStars, 5)
        XCTAssertEqual(viewModel.reviewText, "登录后提交")

        await viewModel.submit(api: api, cache: cache)
        XCTAssertNil(viewModel.sheetRoute)
        XCTAssertTrue(viewModel.hasRated)
        XCTAssertEqual(viewModel.myStars, 5)
    }

    func testRatingCacheUses30MinuteTTLAndLikeInvalidatesIt() async {
        let cache = CommunityCache()
        let query = CommentQuery(scope: .rating, bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        let start = Date(timeIntervalSince1970: 10_000)
        let page = ratingPage(items: [rating(id: 1, stars: 5, content: "缓存")], total: 1)

        await cache.storeCommentPage(page, for: query, now: start)
        let withinTTL = await cache.commentPage(for: query, now: start.addingTimeInterval(29 * 60 + 59))
        let afterTTL = await cache.commentPage(for: query, now: start.addingTimeInterval(30 * 60))
        XCTAssertEqual(withinTTL, page)
        XCTAssertNil(afterTTL)

        let api = FakeAPIClient()
        api.bookCommentsResponses = [.success(page)]
        api.likeCommentResponses = [
            .failure(APIError.timeout),
            .success(CommentLikeResult(liked: true, likeCount: 1))
        ]
        let viewModel = RatingViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        let cached = await cache.commentPage(for: query)
        XCTAssertNotNil(cached)

        await viewModel.comments.toggleLike(
            comment: viewModel.items[0],
            rootCommentID: 0,
            isGuest: false,
            api: api,
            cache: cache
        )

        XCTAssertEqual(viewModel.items[0].liked, false)
        XCTAssertEqual(viewModel.items[0].likeCount, 0)
        XCTAssertNotNil(viewModel.comments.feedbackMessage)
        let afterRollback = await cache.commentPage(for: query)
        XCTAssertNotNil(afterRollback)

        await viewModel.comments.toggleLike(
            comment: viewModel.items[0],
            rootCommentID: 0,
            isGuest: false,
            api: api,
            cache: cache
        )

        XCTAssertEqual(viewModel.items[0].liked, true)
        let afterLike = await cache.commentPage(for: query)
        XCTAssertNil(afterLike)
    }

    private func ratingPage(
        items: [Comment] = [],
        page: Int = 1,
        hasMore: Bool = false,
        total: Int? = nil,
        summary: RatingSummary? = nil,
        state: RatingState? = nil
    ) -> CommentPage {
        CommentPage(
            items: items,
            page: page,
            hasMore: hasMore,
            total: total,
            ratingState: state,
            ratingSummary: summary
        )
    }

    private func rating(
        id: Int,
        stars: Int,
        content: String,
        isMine: Bool = false,
        likeCount: Int = 0
    ) -> Comment {
        Comment(
            id: id,
            author: CommentAuthor(
                uid: id,
                nickname: "读者\(id)",
                avatarURL: nil,
                levelName: "平民",
                level: 1,
                medals: [],
                followed: false,
                canDM: false,
                dmDisabledReason: nil
            ),
            content: content,
            likeCount: likeCount,
            isMine: isMine,
            ratingStars: stars,
            commentType: .rating
        )
    }
}
