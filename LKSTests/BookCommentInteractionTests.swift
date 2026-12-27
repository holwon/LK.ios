import XCTest
@testable import LKS

@MainActor
final class BookCommentInteractionTests: XCTestCase {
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

    func testCommentLinkIncludesBookAndCommentLocation() throws {
        let root = comment(id: 11, content: "根评论")
        let rootLink = try XCTUnwrap(CommentLink.webURL(bookID: 1338, comment: root, rootCommentID: 0))
        XCTAssertEqual(rootLink.host, "www.lightnovel.fun")
        XCTAssertEqual(rootLink.path, "/book/1338")
        XCTAssertEqual(rootLink.query, "comment_id=11")
        XCTAssertEqual(rootLink.fragment, "comment-11")

        let reply = comment(id: 12, rootID: 11, content: "回复")
        let replyLink = try XCTUnwrap(CommentLink.webURL(bookID: 1338, comment: reply, rootCommentID: 11))
        XCTAssertEqual(replyLink.path, "/book/1338")
        XCTAssertEqual(replyLink.query, "comment_id=11&reply_id=12")
        XCTAssertEqual(replyLink.fragment, "comment-12")
    }

    func testCommentLinkBuildsRatingDynamicAndParagraphURLs() throws {
        let root = comment(id: 11, content: "根评论")
        let ratingLink = try XCTUnwrap(CommentLink.webURL(
            context: .rating(bookID: 1338),
            comment: root,
            rootCommentID: 11
        ))
        XCTAssertEqual(ratingLink.path, "/book/1338")
        XCTAssertEqual(ratingLink.query, "rating=1&comment_id=11")
        XCTAssertEqual(ratingLink.fragment, "comment-11")

        let reply = comment(id: 12, rootID: 11, content: "回复")
        let ratingReply = try XCTUnwrap(CommentLink.webURL(
            context: .rating(bookID: 1338),
            comment: reply,
            rootCommentID: 11
        ))
        XCTAssertEqual(ratingReply.query, "rating=1&comment_id=11&reply_id=12")

        let dynamicLink = try XCTUnwrap(CommentLink.webURL(
            context: .dynamic(dynamicID: 501),
            comment: root,
            rootCommentID: 11
        ))
        XCTAssertEqual(dynamicLink.path, "/activity/501")
        XCTAssertNil(dynamicLink.query)
        XCTAssertEqual(dynamicLink.fragment, "comment-11")
        XCTAssertEqual(
            CommentLink.dynamicURL(dynamicID: 501)?.absoluteString,
            "https://www.lightnovel.fun/activity/501"
        )

        let paragraphLink = try XCTUnwrap(CommentLink.webURL(
            context: .paragraph(bookID: 1338, chapterID: 324572, paragraphNo: 7),
            comment: root,
            rootCommentID: 11
        ))
        XCTAssertEqual(paragraphLink.path, "/reader/1338/324572")
        XCTAssertNil(paragraphLink.query)
        XCTAssertEqual(paragraphLink.fragment, "comment-11")
    }

    func testCommentActionsIncludeWebActionsForDynamicAndParagraphComments() {
        let other = comment(id: 2, isMine: false)
        XCTAssertEqual(
            CommentActions.available(for: other, showsReport: true, showsWebActions: true),
            [.reply, .like, .copyLink, .openWeb, .report]
        )
    }

    func testCommentActionsHideDeleteForOthersAndShowReportOnlyWhenEnabled() {
        let mine = comment(id: 1, isMine: true)
        let other = comment(id: 2, isMine: false)

        XCTAssertEqual(
            CommentActions.available(for: mine, showsReport: false),
            [.reply, .like, .copyLink, .openWeb, .delete]
        )
        XCTAssertEqual(
            CommentActions.available(for: other, showsReport: false),
            [.reply, .like, .copyLink, .openWeb]
        )
        XCTAssertEqual(
            CommentActions.available(for: other, showsReport: true),
            [.reply, .like, .copyLink, .openWeb, .report]
        )
    }

    func testGuestComposeTriggersLoginGateAndResumesAfterLogin() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)

        viewModel.openComposer(isGuest: true)

        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertNil(viewModel.composer)
        XCTAssertEqual(viewModel.pendingAction, .compose)
        XCTAssertTrue(viewModel.hasPendingAction)

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.sheetRoute, .composer)
        XCTAssertEqual(viewModel.composer?.mode, .newComment)
        XCTAssertFalse(viewModel.hasPendingAction)
    }

    func testGuestReplyLikeAndDeleteTriggerLoginGate() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)
        let root = comment(id: 1, content: "根评论")

        viewModel.openReply(to: root, rootCommentID: 0, isGuest: true)

        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(
            viewModel.pendingAction,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 0, replyToNickname: nil))
        )

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)
        XCTAssertEqual(viewModel.sheetRoute, .composer)
        XCTAssertEqual(
            viewModel.composer?.mode,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 0, replyToNickname: nil))
        )

        viewModel.dismissComposer()
        viewModel.setSheetRoute(nil, isAuthenticated: true)
        XCTAssertNil(viewModel.composer)

        await viewModel.toggleLike(comment: root, rootCommentID: 0, isGuest: true, api: api, cache: cache)
        XCTAssertTrue(api.likeCommentCalls.isEmpty)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .like(comment: root, rootCommentID: 0))

        viewModel.setSheetRoute(nil, isAuthenticated: false)
        XCTAssertNil(viewModel.pendingAction)

        viewModel.requestDelete(comment: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .delete(comment: root, rootCommentID: 0))
        XCTAssertNil(viewModel.deleteRequest)
    }

    func testPublishRootCommentInsertsAtTopInvalidatesCacheAndDismissesComposer() async {
        let api = FakeAPIClient()
        api.publishCommentResponses = [.success(PublishedComment(commentID: 9001))]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)
        let query = CommentQuery(scope: .book, bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        let cachedBefore = await cache.commentPage(for: query)
        XCTAssertNotNil(cachedBefore)

        viewModel.openComposer(isGuest: false)
        XCTAssertEqual(viewModel.sheetRoute, .composer)
        viewModel.updateComposerText("  新评论内容  ")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishCommentCalls.count, 1)
        XCTAssertEqual(api.publishCommentCalls.first?.bookID, 1338)
        XCTAssertEqual(api.publishCommentCalls.first?.scope, .book)
        XCTAssertEqual(api.publishCommentCalls.first?.content, "新评论内容")
        XCTAssertEqual(api.publishCommentCalls.first?.rootCommentID, 0)
        XCTAssertEqual(api.publishCommentCalls.first?.replyCommentID, 0)
        XCTAssertEqual(api.publishCommentCalls.first?.ratingStars, 0)
        XCTAssertEqual(api.publishCommentCalls.first?.readDurationSeconds, 0)

        XCTAssertEqual(viewModel.items.map(\.id), [9001, 1])
        XCTAssertEqual(viewModel.items.first?.content, "新评论内容")
        XCTAssertEqual(viewModel.items.first?.author.nickname, "我")
        XCTAssertEqual(viewModel.items.first?.isMine, true)
        XCTAssertEqual(viewModel.total, 2)
        XCTAssertNil(viewModel.composer)
        XCTAssertEqual(viewModel.sheetRoute, nil)

        let cachedAfter = await cache.commentPage(for: query)
        XCTAssertNil(cachedAfter)
    }

    func testPublishReplyToRootUpdatesReplyCountAndList() async {
        let api = FakeAPIClient()
        api.publishCommentResponses = [.success(PublishedComment(commentID: 9101))]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)
        let root = comment(id: 1, content: "根评论")

        viewModel.openReply(to: root, rootCommentID: 0, isGuest: false)
        XCTAssertEqual(
            viewModel.composer?.mode,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 0, replyToNickname: nil))
        )
        viewModel.updateComposerText("回复根评论")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishCommentCalls.first?.rootCommentID, 1)
        XCTAssertEqual(api.publishCommentCalls.first?.replyCommentID, 0)
        XCTAssertEqual(api.publishCommentCalls.first?.content, "回复根评论")

        let updatedRoot = try? XCTUnwrap(viewModel.items.first)
        XCTAssertEqual(updatedRoot?.replyCount, 1)
        XCTAssertEqual(updatedRoot?.replies.map(\.id), [9101])
        XCTAssertEqual(updatedRoot?.replies.first?.content, "回复根评论")
        XCTAssertEqual(updatedRoot?.replies.first?.isMine, true)
        XCTAssertNil(updatedRoot?.replies.first?.replyToCommentID)
        XCTAssertNil(updatedRoot?.replies.first?.replyToNickname)
        XCTAssertEqual(viewModel.items.count, 1)
        XCTAssertNil(viewModel.composer)
    }

    func testPublishReplyToReplySendsReplyIDAndUpdatesExpandedReplies() async {
        let api = FakeAPIClient()
        let firstReply = comment(id: 11, rootID: 1, content: "第一条回复")
        let root = comment(id: 1, content: "根评论", replies: [firstReply], replyCount: 1)
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1)),
            .success(CommentPage(items: [firstReply], page: 1, hasMore: false, total: 1))
        ]
        api.publishCommentResponses = [.success(PublishedComment(commentID: 9102))]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.expandReplies(for: root, api: api, cache: cache)

        viewModel.openReply(to: firstReply, rootCommentID: 1, isGuest: false)
        XCTAssertEqual(
            viewModel.composer?.mode,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 11, replyToNickname: "读者11"))
        )
        viewModel.updateComposerText("回复某条回复")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishCommentCalls.first?.rootCommentID, 1)
        XCTAssertEqual(api.publishCommentCalls.first?.replyCommentID, 11)

        XCTAssertEqual(viewModel.items.first?.replyCount, 2)
        XCTAssertEqual(viewModel.displayedReplies(for: viewModel.items[0]).map(\.id), [11, 9102])
        let newReply = viewModel.displayedReplies(for: viewModel.items[0]).last
        XCTAssertEqual(newReply?.replyToCommentID, 11)
        XCTAssertEqual(newReply?.replyToNickname, "读者11")
        XCTAssertEqual(newReply?.isMine, true)
    }

    func testPublishFailurePreservesInputAndShowsErrorThenRetrySucceeds() async {
        let api = FakeAPIClient()
        api.publishCommentResponses = [
            .failure(APIError.network("断网")),
            .success(PublishedComment(commentID: 9201))
        ]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("会失败的内容")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.composer?.text, "会失败的内容")
        XCTAssertEqual(viewModel.composer?.errorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertEqual(viewModel.composer?.isSending, false)
        XCTAssertEqual(viewModel.sheetRoute, .composer)
        XCTAssertEqual(viewModel.items.map(\.id), [1])

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.items.map(\.id), [9201, 1])
        XCTAssertNil(viewModel.composer)
        XCTAssertEqual(api.publishCommentCalls.count, 2)
    }

    func testPublishEmptyContentShowsValidationErrorAndSkipsAPI() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("   \n  ")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.composer?.errorMessage, "请输入评论内容")
        XCTAssertTrue(api.publishCommentCalls.isEmpty)
        XCTAssertNotNil(viewModel.composer)
    }

    func testPublishUnauthorizedShowsLoginPreservesComposerAndResumes() async {
        let api = FakeAPIClient()
        api.publishCommentResponses = [.failure(APIError.unauthorized)]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("失效后保留")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.composer?.text, "失效后保留")
        XCTAssertEqual(viewModel.composer?.errorMessage, "登录已失效，请重新登录")
        XCTAssertEqual(viewModel.composer?.isSending, false)

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.sheetRoute, .composer)
        XCTAssertEqual(viewModel.composer?.text, "失效后保留")
        XCTAssertNil(viewModel.composer?.errorMessage)
    }

    func testPublishUsesServerReturnedCommentWhenPresent() async {
        let api = FakeAPIClient()
        let serverComment = Comment(
            id: 9301,
            author: CommentAuthor(
                uid: 42,
                nickname: "服务端昵称",
                avatarURL: nil,
                levelName: "平民",
                level: 1,
                medals: [],
                followed: false,
                canDM: false,
                dmDisabledReason: nil
            ),
            content: "服务端内容"
        )
        api.publishCommentResponses = [.success(PublishedComment(commentID: 9301, comment: serverComment))]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("本地内容")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.items.first?.id, 9301)
        XCTAssertEqual(viewModel.items.first?.content, "服务端内容")
        XCTAssertEqual(viewModel.items.first?.author.nickname, "服务端昵称")
        XCTAssertEqual(viewModel.items.first?.isMine, true)
    }

    func testLikeTogglesOptimisticallySendsParamsAndInvalidatesCache() async {
        let api = FakeAPIClient()
        api.likeCommentResponses = [
            .success(CommentLikeResult(liked: true, likeCount: 3)),
            .success(CommentLikeResult(liked: false, likeCount: 2))
        ]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache, likeCount: 2, liked: false)
        let query = CommentQuery(scope: .book, bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        let root = viewModel.items[0]

        await viewModel.toggleLike(comment: root, rootCommentID: 0, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(
            api.likeCommentCalls.first,
            FakeAPIClient.LikeCommentCall(bookID: 1338, scope: .book, commentID: 1, like: true)
        )
        XCTAssertEqual(viewModel.items[0].liked, true)
        XCTAssertEqual(viewModel.items[0].likeCount, 3)
        let cachedAfterLike = await cache.commentPage(for: query)
        XCTAssertNil(cachedAfterLike)

        let updated = viewModel.items[0]
        await viewModel.toggleLike(comment: updated, rootCommentID: 0, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(api.likeCommentCalls.last?.like, false)
        XCTAssertEqual(viewModel.items[0].liked, false)
        XCTAssertEqual(viewModel.items[0].likeCount, 2)
    }

    func testLikeFailureRollsBackAndShowsFeedback() async {
        let api = FakeAPIClient()
        api.likeCommentResponses = [.failure(APIError.timeout)]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache, likeCount: 2, liked: false)
        let root = viewModel.items[0]

        await viewModel.toggleLike(comment: root, rootCommentID: 0, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(viewModel.items[0].liked, false)
        XCTAssertEqual(viewModel.items[0].likeCount, 2)
        XCTAssertEqual(viewModel.feedbackMessage, "请求超时，请稍后重试")
    }

    func testLikeOnReplyUpdatesNestedReply() async {
        let api = FakeAPIClient()
        let reply = comment(id: 11, rootID: 1, content: "回复", likeCount: 0, liked: false)
        let root = comment(id: 1, content: "根评论", replies: [reply], replyCount: 1)
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]
        api.likeCommentResponses = [.success(CommentLikeResult(liked: true, likeCount: 1))]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleLike(comment: reply, rootCommentID: 1, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(
            api.likeCommentCalls.first,
            FakeAPIClient.LikeCommentCall(bookID: 1338, scope: .book, commentID: 11, like: true)
        )
        XCTAssertEqual(viewModel.items[0].replies.first?.liked, true)
        XCTAssertEqual(viewModel.items[0].replies.first?.likeCount, 1)
        XCTAssertEqual(viewModel.items[0].likeCount, 0)
    }

    func testLikeUnauthorizedRollsBackShowsLoginAndResumesAfterLogin() async {
        let api = FakeAPIClient()
        api.likeCommentResponses = [
            .failure(APIError.unauthorized),
            .success(CommentLikeResult(liked: true, likeCount: 3))
        ]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache, likeCount: 2, liked: false)

        await viewModel.toggleLike(
            comment: viewModel.items[0],
            rootCommentID: 0,
            isGuest: false,
            api: api,
            cache: cache
        )

        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.items[0].liked, false)
        XCTAssertEqual(viewModel.items[0].likeCount, 2)

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.items[0].liked, true)
        XCTAssertEqual(viewModel.items[0].likeCount, 3)
        XCTAssertEqual(api.likeCommentCalls.map(\.like), [true, true])
    }

    func testDeleteOwnRootCommentRemovesFromListAndUpdatesTotal() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache, extraComment: true)
        let query = CommentQuery(scope: .book, bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        let root = viewModel.items[0]

        viewModel.requestDelete(comment: root, rootCommentID: 0, isGuest: false)
        let request = try? XCTUnwrap(viewModel.deleteRequest)
        XCTAssertNotNil(request)

        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertEqual(
            api.deleteCommentCalls,
            [FakeAPIClient.DeleteCommentCall(bookID: 1338, scope: .book, commentID: 1, rootCommentID: 0)]
        )
        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertEqual(viewModel.total, 1)
        XCTAssertNil(viewModel.deleteRequest)
        let cachedAfterDelete = await cache.commentPage(for: query)
        XCTAssertNil(cachedAfterDelete)
    }

    func testDeleteReplyRemovesFromRepliesAndDecrementsRootCount() async {
        let api = FakeAPIClient()
        let first = comment(id: 11, rootID: 1, content: "回复一")
        let second = comment(id: 12, rootID: 1, content: "回复二")
        let root = comment(id: 1, content: "根评论", replies: [first, second], replyCount: 2)
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.requestDelete(comment: first, rootCommentID: 1, isGuest: false)
        let request = try? XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertEqual(
            api.deleteCommentCalls,
            [FakeAPIClient.DeleteCommentCall(bookID: 1338, scope: .book, commentID: 11, rootCommentID: 1)]
        )
        XCTAssertEqual(viewModel.items[0].replyCount, 1)
        XCTAssertEqual(viewModel.items[0].replies.map(\.id), [12])
        XCTAssertEqual(viewModel.items.count, 1)
    }

    func testDeleteFailureKeepsCommentAndShowsError() async {
        let api = FakeAPIClient()
        api.deleteCommentResponses = [.failure(APIError.business(code: 1000, message: ""))]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)

        viewModel.requestDelete(comment: viewModel.items[0], rootCommentID: 0, isGuest: false)
        let request = try? XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.feedbackMessage, "没有权限访问或者内容已删除")
    }

    func testDeleteOwnRootCommentViaCommandPassedRootIDNormalizesToZeroAndRemovesRoot() async {
        let api = FakeAPIClient()
        let second = comment(id: 2, content: "第二条")
        let root = comment(id: 1, content: "根评论", isMine: true)
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root, second], page: 1, hasMore: false, total: 2))
        ]
        api.deleteCommentResponses = [.success]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.requestDelete(comment: root, rootCommentID: root.id, isGuest: false)
        let request = try? XCTUnwrap(viewModel.deleteRequest)
        XCTAssertEqual(request?.rootCommentID, 0)
        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertEqual(
            api.deleteCommentCalls,
            [FakeAPIClient.DeleteCommentCall(bookID: 1338, scope: .book, commentID: 1, rootCommentID: 0)]
        )
        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertEqual(viewModel.total, 1)
    }

    func testDeleteReplyViaCommandPassedRootIDUpdatesReplyCount() async {
        let api = FakeAPIClient()
        let reply = comment(id: 11, rootID: 1, content: "回复", isMine: true)
        let root = comment(id: 1, content: "根评论", replies: [reply], replyCount: 2)
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]
        api.deleteCommentResponses = [.success]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.requestDelete(comment: reply, rootCommentID: root.id, isGuest: false)
        let request = try? XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertEqual(
            api.deleteCommentCalls,
            [FakeAPIClient.DeleteCommentCall(bookID: 1338, scope: .book, commentID: 11, rootCommentID: 1)]
        )
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.items[0].replyCount, 1)
        XCTAssertTrue(viewModel.items[0].replies.isEmpty)
    }

    func testDeleteUnauthorizedShowsLoginAndResumesAfterLogin() async {
        let api = FakeAPIClient()
        api.deleteCommentResponses = [.failure(APIError.unauthorized)]
        let cache = CommunityCache()
        let viewModel = await makeLoadedViewModel(api: api, cache: cache)

        viewModel.requestDelete(comment: viewModel.items[0], rootCommentID: 0, isGuest: false)
        let request = try? XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.items.map(\.id), [1])

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)

        let resumed = try? XCTUnwrap(viewModel.deleteRequest)
        XCTAssertEqual(resumed?.comment.id, 1)
        XCTAssertEqual(resumed?.rootCommentID, 0)
        XCTAssertEqual(viewModel.sheetRoute, nil)
    }

    private func makeLoadedViewModel(
        api: FakeAPIClient,
        cache: CommunityCache,
        likeCount: Int = 0,
        liked: Bool = false,
        extraComment: Bool = false
    ) async -> BookCommentsViewModel {
        var items = [comment(id: 1, content: "根评论", likeCount: likeCount, liked: liked)]
        if extraComment {
            items.append(comment(id: 2, content: "第二条"))
        }
        api.bookCommentsResponses = [
            .success(CommentPage(items: items, page: 1, hasMore: false, total: items.count))
        ]
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        return viewModel
    }

    private func comment(
        id: Int,
        rootID: Int = 0,
        content: String = "",
        replies: [Comment] = [],
        replyCount: Int = 0,
        likeCount: Int = 0,
        liked: Bool = false,
        isMine: Bool = false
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
            replies: replies,
            isMine: isMine
        )
    }
}
