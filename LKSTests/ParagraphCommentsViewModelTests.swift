import XCTest
@testable import LKS

@MainActor
final class ParagraphCommentsViewModelTests: XCTestCase {
    private let viewer = CommentAuthor(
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

    func testLoadUsesCacheAndAdoptsServerCommentCount() async {
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(
                items: [comment(id: 1, content: "第一条段评")],
                page: 1,
                hasMore: true,
                total: 4,
                commentCount: 4
            ))
        ]
        let cache = CommunityCache()
        let target = makeTarget(initialCount: 1)
        let viewModel = ParagraphCommentsViewModel(target: target)
        var counts: [Int] = []
        viewModel.onCountChanged = { counts.append($0) }

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.commentCount, 4)
        XCTAssertEqual(counts, [4])
        XCTAssertTrue(viewModel.hasMore)
        XCTAssertFalse(viewModel.isEmpty)
        XCTAssertEqual(api.paragraphCommentsCalls.count, 1)
        let query = api.paragraphCommentsCalls.first
        XCTAssertEqual(query?.locator, target.locator)
        XCTAssertEqual(query?.page, 1)
        XCTAssertEqual(query?.pageSize, 20)

        let second = ParagraphCommentsViewModel(target: target)
        await second.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(second.items.map(\.id), [1])
        XCTAssertEqual(second.phase, .loaded)
        XCTAssertEqual(api.paragraphCommentsCalls.count, 1)
    }

    func testRefreshBypassesCacheAndUpdatesItems() async {
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [comment(id: 1)], page: 1, hasMore: true, total: 2, commentCount: 2)),
            .success(ParagraphCommentPage(items: [comment(id: 2)], page: 1, hasMore: false, total: 1, commentCount: 1))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget())
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertEqual(viewModel.commentCount, 1)
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertNil(viewModel.refreshErrorMessage)
        XCTAssertFalse(viewModel.isRefreshing)
        XCTAssertEqual(api.paragraphCommentsCalls.count, 2)

        let cached = ParagraphCommentsViewModel(target: makeTarget(initialCount: 1))
        await cached.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(cached.items.map(\.id), [2])
        XCTAssertEqual(api.paragraphCommentsCalls.count, 2)
    }

    func testRefreshFailureKeepsLoadedContentAndShowsError() async {
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [comment(id: 1)], page: 1, hasMore: true, total: 2, commentCount: 2)),
            .failure(APIError.timeout)
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget())
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.refreshErrorMessage, "请求超时，请稍后重试")
        XCTAssertFalse(viewModel.isRefreshing)
    }

    func testInitialLoadFailureShowsFailedPhaseAndRetryRecovers() async {
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .failure(APIError.network("断网")),
            .success(ParagraphCommentPage(items: [comment(id: 1)], page: 1, hasMore: false, total: 1, commentCount: 1))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget())

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.items.isEmpty)

        await viewModel.retry(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
    }

    func testLoadMoreAppendsNextPageAndRetryRecoversFromFailure() async {
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [comment(id: 1)], page: 1, hasMore: true, total: 3, commentCount: 3)),
            .failure(APIError.timeout),
            .success(ParagraphCommentPage(items: [comment(id: 2)], page: 2, hasMore: false, total: 3, commentCount: 3))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget())
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.loadMore(api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.loadMoreErrorMessage, "请求超时，请稍后重试")
        XCTAssertTrue(viewModel.hasMore)
        XCTAssertFalse(viewModel.isLoadingMore)

        await viewModel.retryLoadMore(api: api, cache: cache)
        XCTAssertEqual(viewModel.items.map(\.id), [1, 2])
        XCTAssertNil(viewModel.loadMoreErrorMessage)
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertEqual(api.paragraphCommentsCalls.map(\.page), [1, 2, 2])
    }

    func testPublishRootCommentInsertsUpdatesCountAndInvalidatesCache() async {
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [comment(id: 1)], page: 1, hasMore: true, total: 2, commentCount: 2))
        ]
        api.publishParagraphCommentResponses = [
            .success(PublishedComment(commentID: 9001))
        ]
        let cache = CommunityCache()
        let target = makeTarget(initialCount: 2)
        let viewModel = ParagraphCommentsViewModel(target: target)
        var counts: [Int] = []
        viewModel.onCountChanged = { counts.append($0) }
        await viewModel.loadIfNeeded(api: api, cache: cache)
        let query = ParagraphCommentQuery(locator: target.locator, page: 1, pageSize: 20)
        let cachedBefore = await cache.paragraphCommentPage(for: query)
        XCTAssertNotNil(cachedBefore)

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("  新段评内容  ")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishParagraphCommentCalls.count, 1)
        let draft = api.publishParagraphCommentCalls.first
        XCTAssertEqual(draft?.locator, target.locator)
        XCTAssertEqual(draft?.excerpt, "段落摘录")
        XCTAssertEqual(draft?.content, "新段评内容")
        XCTAssertEqual(draft?.mentionUIDs, [])

        XCTAssertEqual(viewModel.items.map(\.id), [9001, 1])
        XCTAssertEqual(viewModel.items.first?.content, "新段评内容")
        XCTAssertEqual(viewModel.items.first?.author.nickname, "我")
        XCTAssertEqual(viewModel.items.first?.isMine, true)
        XCTAssertEqual(viewModel.commentCount, 3)
        XCTAssertEqual(counts.last, 3)
        XCTAssertNil(viewModel.composer)
        XCTAssertNil(viewModel.sheetRoute)

        let cachedAfter = await cache.paragraphCommentPage(for: query)
        XCTAssertNil(cachedAfter)
    }

    func testPublishFailurePreservesInputAndShowsError() async {
        let api = FakeAPIClient()
        api.publishParagraphCommentResponses = [
            .failure(APIError.business(code: 5001, message: "发布失败"))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget(initialCount: 2))
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("保留的段评")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.composer?.text, "保留的段评")
        XCTAssertEqual(viewModel.composer?.errorMessage, "发布失败")
        XCTAssertEqual(viewModel.composer?.isSending, false)
        XCTAssertTrue(viewModel.items.isEmpty)
        XCTAssertEqual(viewModel.commentCount, 2)
    }

    func testPublishReplySendsRootAndReplyIDsAndUpdatesRoot() async {
        let root = comment(id: 1, content: "根段评", replies: [], replyCount: 0)
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [root], page: 1, hasMore: false, total: 1, commentCount: 1))
        ]
        api.publishParagraphCommentReplyResponses = [
            .success(PublishedComment(commentID: 9002)),
            .success(PublishedComment(commentID: 9003))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget(initialCount: 1))
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.openReply(to: root, rootCommentID: 0, isGuest: false)
        XCTAssertEqual(
            viewModel.composer?.mode,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 0, replyToNickname: nil))
        )
        viewModel.updateComposerText("回复根段评")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishParagraphCommentReplyCalls.count, 1)
        XCTAssertEqual(api.publishParagraphCommentReplyCalls.first?.rootCommentID, 1)
        XCTAssertEqual(api.publishParagraphCommentReplyCalls.first?.replyToCommentID, 0)
        XCTAssertEqual(api.publishParagraphCommentReplyCalls.first?.content, "回复根段评")
        XCTAssertEqual(api.publishParagraphCommentReplyCalls.first?.locator, viewModel.locator)
        XCTAssertEqual(viewModel.items.first?.replyCount, 1)
        XCTAssertEqual(viewModel.items.first?.replies.map(\.id), [9002])
        XCTAssertEqual(viewModel.commentCount, 1, "回复不改变段评总数")

        let firstReply = try! XCTUnwrap(viewModel.items.first?.replies.first)
        viewModel.openReply(to: firstReply, rootCommentID: 1, isGuest: false)
        XCTAssertEqual(
            viewModel.composer?.mode,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 9002, replyToNickname: "我"))
        )
        viewModel.updateComposerText("回复回复")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishParagraphCommentReplyCalls.count, 2)
        XCTAssertEqual(api.publishParagraphCommentReplyCalls.last?.rootCommentID, 1)
        XCTAssertEqual(api.publishParagraphCommentReplyCalls.last?.replyToCommentID, 9002)
        XCTAssertEqual(viewModel.items.first?.replyCount, 2)
    }

    func testHashMismatchRefreshesParagraphAndRetriesOnce() async {
        let api = FakeAPIClient()
        api.chapterParagraphsResponses = [
            .success(updatedDocument(bodyVersion: 7, paragraphHash: "hash-new", commentCount: 1, text: "更新后的段落"))
        ]
        api.publishParagraphCommentResponses = [
            .failure(APIError.business(code: 1000, message: "paragraph_hash_mismatch")),
            .success(PublishedComment(commentID: 9001))
        ]
        let cache = CommunityCache()
        let target = makeTarget(initialCount: 1)
        let viewModel = ParagraphCommentsViewModel(target: target)
        var locatorUpdates: [ParagraphCommentLocator] = []
        viewModel.onLocatorUpdated = { locatorUpdates.append($0) }

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("重试发表的段评")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.chapterParagraphsCallCount, 1)
        XCTAssertEqual(api.publishParagraphCommentCalls.count, 2)
        XCTAssertEqual(api.publishParagraphCommentCalls[0].locator.bodyVersion, 3)
        XCTAssertEqual(api.publishParagraphCommentCalls[0].locator.paragraphHash, "hash-old")
        XCTAssertEqual(api.publishParagraphCommentCalls[1].locator.bodyVersion, 7)
        XCTAssertEqual(api.publishParagraphCommentCalls[1].locator.paragraphHash, "hash-new")
        XCTAssertEqual(api.publishParagraphCommentCalls[1].excerpt, "更新后的段落")
        XCTAssertEqual(api.publishParagraphCommentCalls[1].content, "重试发表的段评")

        XCTAssertEqual(viewModel.locator.bodyVersion, 7)
        XCTAssertEqual(viewModel.locator.paragraphHash, "hash-new")
        XCTAssertEqual(locatorUpdates.map(\.paragraphHash), ["hash-new"])
        XCTAssertEqual(viewModel.items.map(\.id), [9001])
        XCTAssertNil(viewModel.composer)
        XCTAssertEqual(viewModel.commentCount, 2)
    }

    func testHashMismatchRetryFailurePreservesInputWithoutSecondRetry() async {
        let api = FakeAPIClient()
        api.chapterParagraphsResponses = [
            .success(updatedDocument(bodyVersion: 7, paragraphHash: "hash-new", commentCount: 1, text: "更新后的段落"))
        ]
        api.publishParagraphCommentResponses = [
            .failure(APIError.business(code: 1000, message: "paragraph_hash_mismatch")),
            .failure(APIError.business(code: 1000, message: "paragraph_hash_mismatch"))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget(initialCount: 1))

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("失败也要保留")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.chapterParagraphsCallCount, 1)
        XCTAssertEqual(api.publishParagraphCommentCalls.count, 2)
        XCTAssertEqual(viewModel.composer?.text, "失败也要保留")
        XCTAssertEqual(viewModel.composer?.errorMessage, "paragraph_hash_mismatch")
        XCTAssertEqual(viewModel.composer?.isSending, false)
        XCTAssertTrue(viewModel.items.isEmpty)
        XCTAssertEqual(viewModel.commentCount, 1)
    }

    func testHashMismatchRefreshFailurePreservesInput() async {
        let api = FakeAPIClient()
        api.chapterParagraphsResponses = [
            .failure(APIError.network("断网"))
        ]
        api.publishParagraphCommentResponses = [
            .failure(APIError.business(code: 1000, message: "paragraph_hash_mismatch"))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget(initialCount: 1))

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("刷新失败保留输入")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.chapterParagraphsCallCount, 1)
        XCTAssertEqual(api.publishParagraphCommentCalls.count, 1)
        XCTAssertEqual(viewModel.composer?.text, "刷新失败保留输入")
        XCTAssertEqual(viewModel.composer?.errorMessage, "网络连接失败，请检查网络后重试")
    }

    func testGuestWriteActionsTriggerLoginGateAndResume() async {
        let root = comment(id: 1, content: "根段评")
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [root], page: 1, hasMore: false, total: 1, commentCount: 1))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget())
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.openComposer(isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertNil(viewModel.composer)
        XCTAssertEqual(viewModel.pendingAction, .compose)

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)
        XCTAssertEqual(viewModel.composer?.mode, .newComment)
        XCTAssertNil(viewModel.sheetRoute)

        viewModel.openReply(to: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(
            viewModel.pendingAction,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 0, replyToNickname: nil))
        )
        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)
        XCTAssertEqual(
            viewModel.composer?.mode,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 0, replyToNickname: nil))
        )

        await viewModel.toggleLike(comment: root, rootCommentID: 0, isGuest: true, api: api, cache: cache)
        XCTAssertTrue(api.toggleParagraphCommentVoteCalls.isEmpty)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .like(comment: root, rootCommentID: 0))

        viewModel.requestDelete(comment: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .delete(comment: root, rootCommentID: 0))
        XCTAssertNil(viewModel.deleteRequest)

        viewModel.openReport(comment: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(
            viewModel.pendingAction,
            .report(.paragraphComment(
                bookID: 1338,
                chapterID: 324572,
                volumeID: 9,
                commentID: 1,
                parentID: 0,
                contentSnapshot: "根段评"
            ))
        )
    }

    func testLikeToggleOptimisticUpdateAndRollback() async {
        let root = comment(id: 1, content: "根段评", likeCount: 2, liked: false)
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [root], page: 1, hasMore: false, total: 1, commentCount: 1))
        ]
        api.toggleParagraphCommentVoteResponses = [
            .success(CommentLikeResult(liked: true, likeCount: 3)),
            .failure(APIError.network("断网"))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget())
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleLike(comment: root, rootCommentID: 0, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(api.toggleParagraphCommentVoteCalls.count, 1)
        XCTAssertEqual(api.toggleParagraphCommentVoteCalls.first?.locator, viewModel.locator)
        XCTAssertEqual(api.toggleParagraphCommentVoteCalls.first?.commentID, 1)
        XCTAssertEqual(api.toggleParagraphCommentVoteCalls.first?.like, true)
        XCTAssertEqual(viewModel.items.first?.liked, true)
        XCTAssertEqual(viewModel.items.first?.likeCount, 3)

        let likedComment = viewModel.items[0]
        await viewModel.toggleLike(comment: likedComment, rootCommentID: 0, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(api.toggleParagraphCommentVoteCalls.count, 2)
        XCTAssertEqual(api.toggleParagraphCommentVoteCalls.last?.like, false)
        XCTAssertEqual(viewModel.items.first?.liked, true)
        XCTAssertEqual(viewModel.items.first?.likeCount, 3)
        XCTAssertEqual(viewModel.feedbackMessage, "网络连接失败，请检查网络后重试")
    }

    func testDeleteRootNormalizesReplyIDUpdatesCountAndInvalidatesCache() async {
        let root = comment(id: 1, content: "根段评")
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [root], page: 1, hasMore: false, total: 2, commentCount: 2))
        ]
        let cache = CommunityCache()
        let target = makeTarget(initialCount: 2)
        let viewModel = ParagraphCommentsViewModel(target: target)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        let query = ParagraphCommentQuery(locator: target.locator, page: 1, pageSize: 20)
        let cachedBefore = await cache.paragraphCommentPage(for: query)
        XCTAssertNotNil(cachedBefore)

        viewModel.requestDelete(comment: root, rootCommentID: root.id, isGuest: false)
        let request = try! XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(request, api: api, cache: cache)

        XCTAssertEqual(
            api.deleteParagraphCommentCalls,
            [ParagraphCommentDeleteRequest(locator: target.locator, commentID: 1, replyToCommentID: 0)]
        )
        XCTAssertTrue(viewModel.items.isEmpty)
        XCTAssertEqual(viewModel.commentCount, 1)
        let cachedAfter = await cache.paragraphCommentPage(for: query)
        XCTAssertNil(cachedAfter)
    }

    func testDeleteReplyKeepsRootCountAndRemovesReply() async {
        let reply = comment(id: 11, rootID: 1, content: "回复")
        let root = comment(id: 1, content: "根段评", replies: [reply], replyCount: 1)
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [root], page: 1, hasMore: false, total: 2, commentCount: 2))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget(initialCount: 2))
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.requestDelete(comment: reply, rootCommentID: 1, isGuest: false)
        let request = try! XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(request, api: api, cache: cache)

        XCTAssertEqual(api.deleteParagraphCommentCalls.first?.commentID, 11)
        XCTAssertEqual(api.deleteParagraphCommentCalls.first?.replyToCommentID, 1)
        XCTAssertEqual(viewModel.items.first?.replyCount, 0)
        XCTAssertTrue(viewModel.items.first?.replies.isEmpty == true)
        XCTAssertEqual(viewModel.commentCount, 2)
    }

    func testReportTargetUsesParagraphScopeAndParentIDs() {
        let viewModel = ParagraphCommentsViewModel(target: makeTarget(volumeID: 9))
        let root = comment(id: 1, content: "根段评")
        let reply = comment(id: 11, rootID: 1, content: "回复")

        XCTAssertEqual(
            viewModel.reportTarget(for: root, rootCommentID: 0),
            .paragraphComment(
                bookID: 1338,
                chapterID: 324572,
                volumeID: 9,
                commentID: 1,
                parentID: 0,
                contentSnapshot: "根段评"
            )
        )
        XCTAssertEqual(
            viewModel.reportTarget(for: root, rootCommentID: 1),
            .paragraphComment(
                bookID: 1338,
                chapterID: 324572,
                volumeID: 9,
                commentID: 1,
                parentID: 0,
                contentSnapshot: "根段评"
            )
        )
        XCTAssertEqual(
            viewModel.reportTarget(for: reply, rootCommentID: 1),
            .paragraphComment(
                bookID: 1338,
                chapterID: 324572,
                volumeID: 9,
                commentID: 11,
                parentID: 1,
                contentSnapshot: "回复"
            )
        )
    }

    func testExpandRepliesLoadsParagraphRepliesAcrossPages() async {
        let preview = [
            comment(id: 11, rootID: 1, content: "预览一"),
            comment(id: 12, rootID: 1, content: "预览二")
        ]
        let root = comment(id: 1, content: "根段评", replies: preview, replyCount: 3)
        let api = FakeAPIClient()
        api.paragraphCommentsResponses = [
            .success(ParagraphCommentPage(items: [root], page: 1, hasMore: false, total: 1, commentCount: 1))
        ]
        api.paragraphCommentRepliesResponses = [
            .success(ParagraphCommentPage(items: preview, page: 1, hasMore: true, total: 3, commentCount: 3)),
            .success(ParagraphCommentPage(items: [comment(id: 13, rootID: 1, content: "回复三")], page: 2, hasMore: false, total: 3, commentCount: 3))
        ]
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget())
        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.displayedReplies(for: root).map(\.id), [11, 12])
        XCTAssertTrue(viewModel.canExpandReplies(for: root))

        await viewModel.expandReplies(for: root, api: api, cache: cache)

        XCTAssertTrue(viewModel.expandedReplyIDs.contains(1))
        XCTAssertEqual(viewModel.displayedReplies(for: root).map(\.id), [11, 12, 13])
        XCTAssertEqual(api.paragraphCommentRepliesCalls.map(\.page), [1, 2])
        XCTAssertEqual(api.paragraphCommentRepliesCalls.first?.commentID, 1)
        XCTAssertEqual(api.paragraphCommentRepliesCalls.first?.pageSize, 50)
        XCTAssertEqual(api.paragraphCommentRepliesCalls.first?.locator, viewModel.locator)
    }

    func testEmptyComposerIsRejectedWithoutCallingAPI() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = ParagraphCommentsViewModel(target: makeTarget())

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("   ")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.composer?.errorMessage, "请输入段评内容")
        XCTAssertTrue(api.publishParagraphCommentCalls.isEmpty)
    }

    private func makeTarget(initialCount: Int = 1, volumeID: Int = 9) -> ParagraphCommentTarget {
        ParagraphCommentTarget(
            locator: ParagraphCommentLocator(
                bookID: 1338,
                chapterID: 324572,
                bodyVersion: 3,
                paragraphNo: 5,
                paragraphHash: "hash-old"
            ),
            volumeID: volumeID,
            excerpt: "段落摘录",
            initialCount: initialCount
        )
    }

    private func updatedDocument(
        bodyVersion: Int,
        paragraphHash: String,
        commentCount: Int,
        text: String
    ) -> ChapterDocument {
        ChapterDocument(
            id: 324572,
            bookID: 1338,
            volumeID: 9,
            title: "第二章",
            chapterNo: 2,
            bodyVersion: 3,
            selectionBodyVersion: bodyVersion,
            blocks: [
                .paragraph(ParagraphBlock(
                    number: 5,
                    text: text,
                    indentEm: 0,
                    spacingBefore: 0,
                    spacingAfter: 0,
                    anchorRange: 0..<text.unicodeScalars.count,
                    paragraphHash: paragraphHash,
                    commentCount: commentCount
                ))
            ],
            anchor: nil,
            anchorQuality: .none
        )
    }

    private func comment(
        id: Int,
        rootID: Int = 0,
        content: String = "",
        replies: [Comment] = [],
        replyCount: Int = 0,
        likeCount: Int = 0,
        liked: Bool = false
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
            likeCount: likeCount,
            liked: liked,
            replyCount: replyCount,
            replies: replies
        )
    }
}
