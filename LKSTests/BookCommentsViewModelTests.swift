import XCTest
@testable import LKS

@MainActor
final class BookCommentsViewModelTests: XCTestCase {
    func testLoadFetchesHotCommentsAndUsesCacheOnSecondLoad() async {
        let api = FakeAPIClient()
        let summary = RatingSummary(average: 4.8, count: 30, displayable: true, status: "visible")
        api.bookCommentsResponses = [
            .success(CommentPage(
                items: [comment(id: 1, content: "热门评论")],
                page: 1,
                hasMore: true,
                total: 30,
                ratingState: RatingState(hasRated: false, ratingStars: 0, commentID: 0),
                ratingSummary: summary
            ))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.sort, .hot)
        XCTAssertTrue(viewModel.hasMore)
        XCTAssertEqual(viewModel.total, 30)
        XCTAssertEqual(viewModel.ratingSummary, summary)
        XCTAssertFalse(viewModel.isEmpty)
        XCTAssertEqual(api.bookCommentsCalls.count, 1)
        XCTAssertEqual(api.bookCommentsCalls.first?.scope, .book)
        XCTAssertEqual(api.bookCommentsCalls.first?.bookID, 1338)
        XCTAssertEqual(api.bookCommentsCalls.first?.commentID, 0)
        XCTAssertEqual(api.bookCommentsCalls.first?.page, 1)
        XCTAssertEqual(api.bookCommentsCalls.first?.pageSize, 20)
        XCTAssertEqual(api.bookCommentsCalls.first?.sort, .hot)

        let second = BookCommentsViewModel(bookID: 1338)
        await second.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(second.items.map(\.id), [1])
        XCTAssertEqual(second.phase, .loaded)
        XCTAssertEqual(api.bookCommentsCalls.count, 1)
    }

    func testSelectSortReloadsLatestAndResetsPagination() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1)], page: 1, hasMore: true, total: 3)),
            .success(CommentPage(items: [comment(id: 2)], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.selectSort(.latest, api: api, cache: cache)

        XCTAssertEqual(viewModel.sort, .latest)
        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertEqual(api.bookCommentsCalls.map(\.sort), [.hot, .latest])
        XCTAssertEqual(api.bookCommentsCalls.map(\.page), [1, 1])
    }

    func testLoadMoreAppendsNextPageAndUsesCache() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1), comment(id: 2)], page: 1, hasMore: true, total: 3)),
            .success(CommentPage(items: [comment(id: 3)], page: 2, hasMore: false, total: 3))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.loadMore(api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [1, 2, 3])
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertFalse(viewModel.isLoadingMore)
        XCTAssertNil(viewModel.loadMoreErrorMessage)
        XCTAssertEqual(api.bookCommentsCalls.map(\.page), [1, 2])

        await viewModel.loadMore(api: api, cache: cache)
        XCTAssertEqual(api.bookCommentsCalls.count, 2)

        let cached = BookCommentsViewModel(bookID: 1338)
        await cached.loadIfNeeded(api: api, cache: cache)
        await cached.loadMore(api: api, cache: cache)

        XCTAssertEqual(cached.items.map(\.id), [1, 2, 3])
        XCTAssertEqual(api.bookCommentsCalls.count, 2)
    }

    func testLoadMoreFailureKeepsItemsAndRetryRecovers() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1)], page: 1, hasMore: true, total: 2)),
            .failure(APIError.network("断网")),
            .success(CommentPage(items: [comment(id: 2)], page: 2, hasMore: false, total: 2))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.loadMore(api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.loadMoreErrorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertFalse(viewModel.isLoadingMore)
        XCTAssertTrue(viewModel.hasMore)

        await viewModel.retryLoadMore(api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [1, 2])
        XCTAssertNil(viewModel.loadMoreErrorMessage)
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertEqual(api.bookCommentsCalls.map(\.page), [1, 2, 2])
    }

    func testRefreshBypassesCacheAndUpdatesItems() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1)], page: 1, hasMore: true, total: 2)),
            .success(CommentPage(items: [comment(id: 2)], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertNil(viewModel.refreshErrorMessage)
        XCTAssertEqual(api.bookCommentsCalls.count, 2)

        let cached = BookCommentsViewModel(bookID: 1338)
        await cached.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(cached.items.map(\.id), [2])
        XCTAssertEqual(api.bookCommentsCalls.count, 2)
    }

    func testRefreshFailureKeepsLoadedContentAndShowsRetryableError() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1)], page: 1, hasMore: true, total: 2)),
            .failure(APIError.timeout)
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.refreshErrorMessage, "请求超时，请稍后重试")
    }

    func testInitialLoadFailureShowsFailedPhaseAndRetryRecovers() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .failure(APIError.network("断网")),
            .success(CommentPage(items: [comment(id: 1)], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.items.isEmpty)

        await viewModel.retry(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
    }

    func testEmptyCommentsShowLoadedEmptyState() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [], page: 1, hasMore: false, total: 0))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertTrue(viewModel.items.isEmpty)
        XCTAssertTrue(viewModel.isEmpty)
        XCTAssertFalse(viewModel.hasMore)
    }

    func testExpandRepliesLoadsAllPagesAndPreviewIsCappedAtTwo() async {
        let preview = [
            comment(id: 11, rootID: 1, content: "预览一"),
            comment(id: 12, rootID: 1, content: "预览二"),
            comment(id: 13, rootID: 1, content: "预览三")
        ]
        let root = comment(id: 1, content: "根评论", replies: preview, replyCount: 5)
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1)),
            .success(CommentPage(
                items: [
                    comment(id: 11, rootID: 1, content: "预览一"),
                    comment(id: 12, rootID: 1, content: "预览二"),
                    comment(id: 13, rootID: 1, content: "预览三")
                ],
                page: 1,
                hasMore: true,
                total: 5
            )),
            .success(CommentPage(
                items: [
                    comment(id: 14, rootID: 1, content: "回复四"),
                    comment(id: 15, rootID: 1, content: "回复五")
                ],
                page: 2,
                hasMore: false,
                total: 5
            ))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.displayedReplies(for: root).map(\.id), [11, 12])

        await viewModel.expandReplies(for: root, api: api, cache: cache)

        XCTAssertTrue(viewModel.expandedReplyIDs.contains(1))
        XCTAssertNil(viewModel.replyErrors[1])
        XCTAssertFalse(viewModel.loadingReplyIDs.contains(1))
        XCTAssertEqual(viewModel.displayedReplies(for: root).map(\.id), [11, 12, 13, 14, 15])
        let replyCalls = api.bookCommentsCalls.filter { $0.commentID == 1 }
        XCTAssertEqual(replyCalls.map(\.page), [1, 2])
        XCTAssertEqual(replyCalls.first?.pageSize, 50)
    }

    func testReplyLoadFailureKeepsPreviewAndRetryRecovers() async {
        let preview = [comment(id: 21, rootID: 2, content: "预览")]
        let root = comment(id: 2, content: "根评论", replies: preview, replyCount: 3)
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1)),
            .failure(APIError.timeout),
            .success(CommentPage(
                items: [
                    comment(id: 21, rootID: 2, content: "预览"),
                    comment(id: 22, rootID: 2, content: "回复二"),
                    comment(id: 23, rootID: 2, content: "回复三")
                ],
                page: 1,
                hasMore: false,
                total: 3
            ))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.expandReplies(for: root, api: api, cache: cache)

        XCTAssertEqual(viewModel.replyErrors[2], "请求超时，请稍后重试")
        XCTAssertNil(viewModel.loadedReplies[2])
        XCTAssertEqual(viewModel.displayedReplies(for: root).map(\.id), [21])

        await viewModel.retryReplies(for: root, api: api, cache: cache)

        XCTAssertNil(viewModel.replyErrors[2])
        XCTAssertEqual(viewModel.displayedReplies(for: root).map(\.id), [21, 22, 23])
    }

    func testEmojiCatalogIsLoadedAndCached() async {
        let emoji = CommentEmoji(
            id: 815,
            code: "[s:1]",
            url: URL(string: "https://static.example.test/ls1.gif")!,
            width: 60,
            height: 67
        )
        let api = FakeAPIClient()
        api.commentEmojis = [emoji]
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1)], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.emojiCatalog["[s:1]"], emoji)
        XCTAssertEqual(api.commentEmojiCallCount, 1)

        let second = BookCommentsViewModel(bookID: 1338)
        await second.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(second.emojiCatalog["[s:1]"], emoji)
        XCTAssertEqual(api.commentEmojiCallCount, 1)
    }

    func testEmojiFailureDoesNotFailComments() async {
        let api = FakeAPIClient()
        api.commentEmojiError = APIError.network("表情失败")
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1)], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertTrue(viewModel.emojiCatalog.isEmpty)
    }

    private func comment(
        id: Int,
        rootID: Int = 0,
        content: String = "",
        replies: [Comment] = [],
        replyCount: Int = 0
    ) -> Comment {
        Comment(
            id: id,
            rootCommentID: rootID,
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
            replyCount: replyCount,
            replies: replies
        )
    }
}
