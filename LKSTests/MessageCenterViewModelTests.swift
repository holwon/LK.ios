import XCTest
@testable import LKS

@MainActor
final class MessageCenterViewModelTests: XCTestCase {
    func testDefaultTabsIncludeDMFirstAndKeepSixCategories() {
        let viewModel = MessageCenterViewModel()

        XCTAssertEqual(viewModel.tabs, [.dm, .reply, .mention, .like, .fan, .system])
        XCTAssertEqual(viewModel.selectedCategory, .dm)
        XCTAssertEqual(MessageCategory.dm.displayName, "我的消息")
        XCTAssertEqual(MessageCategory.mention.displayName, "@ 我的")
        XCTAssertEqual(MessageCategory.system.displayName, "系统通知")
    }

    func testOpenDMDoesNotMarkReadOrClearUnreadUntilConversationOpens() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 3, replyCount: 1, dmCount: 2))
        ]
        let store = MessageUnreadStore(cache: MessageCache())
        await store.refresh(api: api, isLoggedIn: true)
        let viewModel = MessageCenterViewModel()

        await viewModel.open(category: .dm, api: api, cache: store.cache, store: store, isLoggedIn: true)

        XCTAssertEqual(viewModel.selectedCategory, .dm)
        XCTAssertTrue(api.messageListCalls.isEmpty)
        XCTAssertEqual(api.markDMReadCallCount, 0, "仅进入消息中心不应调用 dm-mark-read")
        XCTAssertTrue(api.markMessagesReadCalls.isEmpty)
        XCTAssertEqual(store.unreadCount(for: .dm), 2)
        XCTAssertEqual(store.unreadCount(for: .reply), 1)
        XCTAssertEqual(store.totalUnread, 3)
        XCTAssertEqual(viewModel.phase, .idle)
    }

    func testOpenLoadsSelectedCategoryAndMarksItRead() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 2, replyCount: 2))
        ]
        api.messageListResponses = [
            .success(MessagePage(
                items: [makeMessage(1, category: .reply, unread: true)],
                page: 1,
                hasMore: false,
                total: 1
            ))
        ]
        let store = MessageUnreadStore(cache: MessageCache())
        await store.refresh(api: api, isLoggedIn: true)
        let viewModel = MessageCenterViewModel()

        await viewModel.open(
            category: .reply,
            api: api,
            cache: store.cache,
            store: store,
            isLoggedIn: true
        )

        XCTAssertEqual(viewModel.selectedCategory, .reply)
        XCTAssertEqual(api.messageListCalls, [FakeAPIClient.MessageListCall(category: .reply, page: 1, pageSize: 20)])
        XCTAssertEqual(api.markMessagesReadCalls, [.category(.reply)])
        XCTAssertEqual(store.unreadCount(for: .reply), 0)
        XCTAssertEqual(store.totalUnread, 0)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.items.map(\.unread), [false])
    }

    func testPaginationUsesCacheAndKeepsItemsOnLoadMoreFailure() async {
        let api = FakeAPIClient()
        api.messageListResponses = [
            .success(MessagePage(
                items: [makeMessage(1, category: .reply)],
                page: 1,
                hasMore: true,
                total: 2
            )),
            .failure(APIError.network("断网")),
            .success(MessagePage(
                items: [makeMessage(2, category: .reply)],
                page: 2,
                hasMore: false,
                total: 2
            ))
        ]
        let cache = MessageCache()
        let viewModel = MessageCenterViewModel(initialCategory: .reply)
        await viewModel.loadIfNeeded(category: .reply, api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.id), [1])

        let cached = MessageCenterViewModel(initialCategory: .reply)
        await cached.loadIfNeeded(category: .reply, api: api, cache: cache)
        XCTAssertEqual(cached.items.map(\.id), [1])
        XCTAssertEqual(api.messageListCalls.count, 1)

        await viewModel.loadMore(api: api, cache: cache, isLoggedIn: true)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.loadMoreErrorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertFalse(viewModel.isLoadingMore)
        XCTAssertTrue(viewModel.hasMore)

        await viewModel.retryLoadMore(api: api, cache: cache, isLoggedIn: true)
        XCTAssertEqual(viewModel.items.map(\.id), [1, 2])
        XCTAssertNil(viewModel.loadMoreErrorMessage)
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertEqual(api.messageListCalls.map(\.page), [1, 2, 2])
    }

    func testRefreshBypassesCacheAndFailureKeepsItems() async {
        let api = FakeAPIClient()
        api.messageListResponses = [
            .success(MessagePage(items: [makeMessage(1, category: .like)], page: 1, hasMore: false, total: 1)),
            .failure(APIError.timeout),
            .success(MessagePage(items: [makeMessage(2, category: .like)], page: 1, hasMore: false, total: 1))
        ]
        let cache = MessageCache()
        let viewModel = MessageCenterViewModel(initialCategory: .like)
        await viewModel.loadIfNeeded(category: .like, api: api, cache: cache)

        await viewModel.refresh(api: api, cache: cache, isLoggedIn: true)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.refreshErrorMessage, "请求超时，请稍后重试")

        await viewModel.refresh(api: api, cache: cache, isLoggedIn: true)
        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertNil(viewModel.refreshErrorMessage)
        XCTAssertEqual(api.messageListCalls.count, 3)
    }

    func testInitialLoadFailureShowsFailedPhaseAndRetryRecovers() async {
        let api = FakeAPIClient()
        api.messageListResponses = [
            .failure(APIError.network("断网")),
            .success(MessagePage(items: [makeMessage(1, category: .fan)], page: 1, hasMore: false, total: 1))
        ]
        let cache = MessageCache()
        let viewModel = MessageCenterViewModel(initialCategory: .fan)

        await viewModel.loadIfNeeded(category: .fan, api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.items.isEmpty)

        await viewModel.retry(api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
    }

    func testMarkAllReadClearsLocalUnreadAndCallsAllScope() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 4, replyCount: 2, likeCount: 2))
        ]
        api.messageListResponses = [
            .success(MessagePage(items: [makeMessage(1, category: .reply, unread: true)], page: 1, hasMore: false, total: 1))
        ]
        let store = MessageUnreadStore(cache: MessageCache())
        await store.refresh(api: api, isLoggedIn: true)
        let viewModel = MessageCenterViewModel(initialCategory: .reply)
        await viewModel.loadIfNeeded(category: .reply, api: api, cache: store.cache)
        XCTAssertEqual(viewModel.items.first?.unread, true)

        await viewModel.markAllRead(api: api, store: store, isLoggedIn: true)

        XCTAssertEqual(store.summary, .zero)
        XCTAssertEqual(api.markMessagesReadCalls, [.all])
        XCTAssertEqual(viewModel.items.first?.unread, false)
        XCTAssertFalse(viewModel.isMarkingAllRead)
    }

    func testSendBookCommentReplyUsesRootAndReplyIDs() async {
        let api = FakeAPIClient()
        api.publishCommentResponses = [.success(PublishedComment(commentID: 999))]
        let viewModel = MessageCenterViewModel()
        let item = makeMessage(
            1,
            target: .bookComment(bookID: 1338, volumeID: 0, commentID: 100),
            replyID: 101,
            commentID: 100,
            rootCommentID: 100
        )
        viewModel.beginReply(to: item)
        viewModel.updateReplyText("  谢谢分享  ")

        await viewModel.sendReply(api: api, cache: MessageCache(), isLoggedIn: true)

        XCTAssertEqual(api.publishCommentCalls.count, 1)
        let draft = try! XCTUnwrap(api.publishCommentCalls.first)
        XCTAssertEqual(draft.bookID, 1338)
        XCTAssertEqual(draft.scope, .book)
        XCTAssertEqual(draft.content, "谢谢分享")
        XCTAssertEqual(draft.rootCommentID, 100)
        XCTAssertEqual(draft.replyCommentID, 101)
        XCTAssertNil(viewModel.replyItem)
        XCTAssertEqual(viewModel.replyText, "")
        XCTAssertNil(viewModel.replyErrorMessage)
        XCTAssertEqual(viewModel.feedbackMessage, "回复成功")
    }

    func testSendBookCommentReplyToTopLevelAndVolumeAndRatingScopes() async {
        let api = FakeAPIClient()
        api.publishCommentResponses = [
            .success(PublishedComment(commentID: 1)),
            .success(PublishedComment(commentID: 2)),
            .success(PublishedComment(commentID: 3))
        ]
        let viewModel = MessageCenterViewModel()

        let topLevel = makeMessage(
            1,
            target: .bookComment(bookID: 1338, volumeID: 0, commentID: 100),
            commentID: 100
        )
        viewModel.beginReply(to: topLevel)
        viewModel.updateReplyText("顶层回复")
        await viewModel.sendReply(api: api, cache: MessageCache(), isLoggedIn: true)

        let volume = makeMessage(
            2,
            target: .bookComment(bookID: 1338, volumeID: 9, commentID: 100),
            commentID: 100,
            rootCommentID: 100
        )
        viewModel.beginReply(to: volume)
        viewModel.updateReplyText("本卷回复")
        await viewModel.sendReply(api: api, cache: MessageCache(), isLoggedIn: true)

        let rating = makeMessage(
            3,
            target: .bookComment(bookID: 1338, volumeID: 0, commentID: 100),
            commentID: 100,
            rootCommentID: 100,
            targetType: "rating_comment"
        )
        viewModel.beginReply(to: rating)
        viewModel.updateReplyText("评分回复")
        await viewModel.sendReply(api: api, cache: MessageCache(), isLoggedIn: true)

        XCTAssertEqual(api.publishCommentCalls.count, 3)
        XCTAssertEqual(api.publishCommentCalls[0].rootCommentID, 100)
        XCTAssertEqual(api.publishCommentCalls[0].replyCommentID, 0)
        XCTAssertEqual(api.publishCommentCalls[1].scope, .volume(volumeID: 9))
        XCTAssertEqual(api.publishCommentCalls[1].rootCommentID, 100)
        XCTAssertEqual(api.publishCommentCalls[1].replyCommentID, 0)
        XCTAssertEqual(api.publishCommentCalls[2].scope, .rating)
    }

    func testSendParagraphAndDynamicRepliesUseCorrectDrafts() async {
        let api = FakeAPIClient()
        api.publishParagraphCommentReplyResponses = [.success(PublishedComment(commentID: 301))]
        api.publishDynamicCommentResponses = [.success(PublishedComment(commentID: 302))]
        let viewModel = MessageCenterViewModel()

        let paragraph = makeMessage(
            1,
            target: .paragraphComment(bookID: 1338, chapterID: 324572, paragraphNo: 5),
            replyID: 201,
            commentID: 200,
            rootCommentID: 200,
            paragraphHash: "hash-5",
            bodyVersion: 7
        )
        viewModel.beginReply(to: paragraph)
        viewModel.updateReplyText("段评回复")
        await viewModel.sendReply(api: api, cache: MessageCache(), isLoggedIn: true)

        let paragraphDraft = try! XCTUnwrap(api.publishParagraphCommentReplyCalls.first)
        XCTAssertEqual(paragraphDraft.locator.bookID, 1338)
        XCTAssertEqual(paragraphDraft.locator.chapterID, 324572)
        XCTAssertEqual(paragraphDraft.locator.bodyVersion, 7)
        XCTAssertEqual(paragraphDraft.locator.paragraphNo, 5)
        XCTAssertEqual(paragraphDraft.locator.paragraphHash, "hash-5")
        XCTAssertEqual(paragraphDraft.rootCommentID, 200)
        XCTAssertEqual(paragraphDraft.replyToCommentID, 201)
        XCTAssertEqual(paragraphDraft.content, "段评回复")

        let dynamic = makeMessage(
            2,
            target: .dynamicComment(dynamicID: 501, commentID: 101),
            replyID: 102,
            commentID: 101,
            rootCommentID: 101
        )
        viewModel.beginReply(to: dynamic)
        viewModel.updateReplyText("动态回复")
        await viewModel.sendReply(api: api, cache: MessageCache(), isLoggedIn: true)

        XCTAssertEqual(api.publishDynamicCommentCalls, [
            DynamicCommentDraft(dynamicID: 501, content: "动态回复", replyCommentID: 102)
        ])
    }

    func testSendReplyFailurePreservesInputAndShowsError() async {
        let api = FakeAPIClient()
        api.publishCommentResponses = [.failure(APIError.network("断网"))]
        let viewModel = MessageCenterViewModel()
        let item = makeMessage(
            1,
            target: .bookComment(bookID: 1338, volumeID: 0, commentID: 100),
            commentID: 100
        )
        viewModel.beginReply(to: item)
        viewModel.updateReplyText("保留这段输入")

        await viewModel.sendReply(api: api, cache: MessageCache(), isLoggedIn: true)

        XCTAssertEqual(viewModel.replyItem, item)
        XCTAssertEqual(viewModel.replyText, "保留这段输入")
        XCTAssertEqual(viewModel.replyErrorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertFalse(viewModel.isSendingReply)
        XCTAssertNil(viewModel.feedbackMessage)
    }

    func testLikeBookCommentUsesSourceCommentIDAndRollsBackOnFailure() async {
        let api = FakeAPIClient()
        api.likeCommentResponses = [
            .success(CommentLikeResult(liked: true, likeCount: 3)),
            .failure(APIError.network("断网"))
        ]
        let viewModel = MessageCenterViewModel()
        let item = makeMessage(
            1,
            target: .bookComment(bookID: 1338, volumeID: 9, commentID: 100),
            replyID: 101,
            commentID: 100,
            rootCommentID: 100
        )

        await viewModel.toggleLike(for: item, api: api, cache: MessageCache(), isLoggedIn: true)

        XCTAssertEqual(api.likeCommentCalls, [
            FakeAPIClient.LikeCommentCall(
                bookID: 1338,
                scope: .volume(volumeID: 9),
                commentID: 101,
                like: true
            )
        ])
        XCTAssertTrue(viewModel.likedItemIDs.contains(1))
        XCTAssertTrue(viewModel.inFlightLikeIDs.isEmpty)

        await viewModel.toggleLike(for: item, api: api, cache: MessageCache(), isLoggedIn: true)

        XCTAssertEqual(api.likeCommentCalls.map(\.like), [true, false])
        XCTAssertTrue(viewModel.likedItemIDs.contains(1))
        XCTAssertEqual(viewModel.feedbackMessage, "网络连接失败，请检查网络后重试")
        XCTAssertTrue(viewModel.inFlightLikeIDs.isEmpty)
    }

    func testLikeParagraphAndDynamicCommentsUseSourceIDsAndLocators() async {
        let api = FakeAPIClient()
        api.toggleParagraphCommentVoteResponses = [.success(CommentLikeResult(liked: true))]
        api.toggleDynamicCommentVoteResponses = [.success(CommentLikeResult(liked: true))]
        let viewModel = MessageCenterViewModel()

        let paragraph = makeMessage(
            1,
            target: .paragraphComment(bookID: 1338, chapterID: 324572, paragraphNo: 5),
            replyID: 201,
            commentID: 200,
            rootCommentID: 200,
            paragraphHash: "hash-5",
            bodyVersion: 7
        )
        await viewModel.toggleLike(for: paragraph, api: api, cache: MessageCache(), isLoggedIn: true)

        let vote = try! XCTUnwrap(api.toggleParagraphCommentVoteCalls.first)
        XCTAssertEqual(vote.locator.bookID, 1338)
        XCTAssertEqual(vote.locator.chapterID, 324572)
        XCTAssertEqual(vote.locator.bodyVersion, 7)
        XCTAssertEqual(vote.locator.paragraphNo, 5)
        XCTAssertEqual(vote.locator.paragraphHash, "hash-5")
        XCTAssertEqual(vote.commentID, 201)
        XCTAssertEqual(vote.like, true)

        let dynamic = makeMessage(
            2,
            target: .dynamicComment(dynamicID: 501, commentID: 101),
            replyID: 102,
            commentID: 101
        )
        await viewModel.toggleLike(for: dynamic, api: api, cache: MessageCache(), isLoggedIn: true)

        XCTAssertEqual(api.toggleDynamicCommentVoteCalls, [
            FakeAPIClient.DynamicCommentVoteCall(dynamicID: 501, commentID: 102, like: true)
        ])
        XCTAssertTrue(viewModel.likedItemIDs.contains(1))
        XCTAssertTrue(viewModel.likedItemIDs.contains(2))
    }

    func testRouteResolverMapsTargetsToRoutes() {
        let volume = makeMessage(1, target: .bookComment(bookID: 1338, volumeID: 9, commentID: 55))
        if case .reader(let target, let volumeID, let paragraphNo) = MessageRouteResolver.route(for: volume) {
            XCTAssertEqual(target.bookID, 1338)
            XCTAssertEqual(volumeID, 9)
            XCTAssertNil(paragraphNo)
        } else {
            XCTFail("本卷评论应进入阅读器")
        }

        let paragraph = makeMessage(2, target: .paragraphComment(bookID: 1338, chapterID: 324572, paragraphNo: 5))
        if case .reader(let target, let volumeID, let paragraphNo) = MessageRouteResolver.route(for: paragraph) {
            XCTAssertEqual(target.bookID, 1338)
            XCTAssertEqual(target.chapterID, 324572)
            XCTAssertNil(volumeID)
            XCTAssertEqual(paragraphNo, 5)
        } else {
            XCTFail("段评应进入阅读器")
        }

        XCTAssertEqual(
            MessageRouteResolver.route(for: makeMessage(3, target: .dynamicComment(dynamicID: 501, commentID: 101))),
            .dynamicDetailComment(dynamicID: 501, commentID: 101)
        )
        XCTAssertEqual(
            MessageRouteResolver.route(for: makeMessage(4, target: .user(uid: 42))),
            .userProfile(uid: 42)
        )
        XCTAssertEqual(
            MessageRouteResolver.route(for: makeMessage(5, target: .book(bookID: 1338))),
            .bookDetail(bookID: 1338)
        )
        XCTAssertEqual(
            MessageRouteResolver.route(for: makeMessage(6, target: .bookComment(bookID: 1338, volumeID: 0, commentID: 77))),
            .bookDetailComment(bookID: 1338, commentID: 77)
        )
        XCTAssertEqual(
            MessageRouteResolver.route(for: makeMessage(8, target: .ratingComment(bookID: 1338, commentID: 78))),
            .bookDetailRatingComment(bookID: 1338, commentID: 78)
        )
        XCTAssertEqual(
            MessageRouteResolver.route(for: makeMessage(9, target: .ratingComment(bookID: 1338, commentID: 0))),
            .bookDetail(bookID: 1338)
        )
        XCTAssertNil(MessageRouteResolver.route(for: makeMessage(7, target: .none)))
    }

    func testReaderDeepLinkStateConsumesEachDeepLinkOnce() {
        var state = ReaderDeepLinkState(volumeCommentsVolumeID: 9, paragraphNo: 12)
        XCTAssertTrue(state.hasPendingVolumeComments)
        XCTAssertTrue(state.hasPendingParagraphComment)
        XCTAssertEqual(state.consumeVolumeComments(), 9)
        XCTAssertNil(state.consumeVolumeComments())
        XCTAssertEqual(state.consumeParagraphNo(), 12)
        XCTAssertNil(state.consumeParagraphNo())

        var invalid = ReaderDeepLinkState(volumeCommentsVolumeID: 0, paragraphNo: -1)
        XCTAssertFalse(invalid.hasPendingVolumeComments)
        XCTAssertFalse(invalid.hasPendingParagraphComment)
        XCTAssertNil(invalid.consumeVolumeComments())
        XCTAssertNil(invalid.consumeParagraphNo())
    }
}
