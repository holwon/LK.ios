import UIKit
import XCTest
@testable import LKS

@MainActor
final class DynamicCommentsViewModelTests: XCTestCase {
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

    func testLoadsCommentsCachesThirtyMinutesAndMarksMineByViewerUID() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let root = makeDynamicComment(
            1,
            author: makeAuthor(uid: 42, nickname: "我"),
            content: "我的评论",
            replyCount: 1
        )
        api.dynamicCommentsResponses = [
            .success(
                DynamicCommentPage(
                    items: [root],
                    page: 1,
                    hasMore: true,
                    total: 3,
                    nextCursor: "c1"
                )
            )
        ]
        var counts: [Int] = []
        let viewModel = DynamicCommentsViewModel(dynamicID: 501, initialCommentCount: 1)
        viewModel.onCommentCountChanged = { counts.append($0) }
        viewModel.applyViewerUID(42)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        let query = DynamicCommentQuery(dynamicID: 501, pageSize: 20)
        XCTAssertEqual(api.dynamicCommentsCalls, [query])
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertTrue(viewModel.items[0].isMine)
        XCTAssertEqual(viewModel.commentCount, 3)
        XCTAssertEqual(counts, [3])
        XCTAssertTrue(viewModel.hasMore)
        XCTAssertEqual(viewModel.nextCursor, "c1")

        let cached = await cache.dynamicCommentPage(for: query)
        XCTAssertEqual(cached?.items.map(\.id), [1])

        let secondViewModel = DynamicCommentsViewModel(dynamicID: 501)
        secondViewModel.applyViewerUID(42)
        await secondViewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(api.dynamicCommentsCalls.count, 1)
        XCTAssertEqual(secondViewModel.items.map(\.id), [1])
        XCTAssertTrue(secondViewModel.items[0].isMine)
        XCTAssertEqual(secondViewModel.phase, .loaded)
    }

    func testExpiredCacheRefetchesAndRefreshBypassesCache() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let query = DynamicCommentQuery(dynamicID: 501, pageSize: 20)
        await cache.storeDynamicCommentPage(
            DynamicCommentPage(items: [makeDynamicComment(9)]),
            for: query,
            now: Date().addingTimeInterval(-31 * 60)
        )
        api.dynamicCommentsResponses = [
            .success(DynamicCommentPage(items: [makeDynamicComment(1)], page: 1, hasMore: true, total: 2, nextCursor: "c1")),
            .success(DynamicCommentPage(items: [makeDynamicComment(2)], page: 1, hasMore: false, total: 1))
        ]
        let viewModel = DynamicCommentsViewModel(dynamicID: 501)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(api.dynamicCommentsCalls.count, 1)
        XCTAssertEqual(viewModel.items.map(\.id), [1])

        await cache.storeDynamicCommentPage(
            DynamicCommentPage(items: [makeDynamicComment(1)]),
            for: query
        )
        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(api.dynamicCommentsCalls.count, 2)
        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertFalse(viewModel.hasMore)
        let refreshed = await cache.dynamicCommentPage(for: query)
        XCTAssertEqual(refreshed?.items.map(\.id), [2])
    }

    func testLoadMoreUsesCursorAndDeduplicates() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [makeDynamicComment(1), makeDynamicComment(2)],
            total: 3,
            hasMore: true,
            nextCursor: "c1"
        )
        api.dynamicCommentsResponses = [
            .success(
                DynamicCommentPage(
                    items: [makeDynamicComment(2), makeDynamicComment(3)],
                    page: 2,
                    hasMore: false,
                    total: 3
                )
            )
        ]

        await viewModel.loadMore(api: api, cache: cache)

        XCTAssertEqual(api.dynamicCommentsCalls.last, DynamicCommentQuery(
            dynamicID: 501,
            commentID: 0,
            cursor: "c1",
            sort: .latest,
            page: 2,
            pageSize: 20
        ))
        XCTAssertEqual(viewModel.items.map(\.id), [1, 2, 3])
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertNil(viewModel.nextCursor)
        XCTAssertNil(viewModel.loadMoreErrorMessage)
    }

    func testSelectSortReloadsWithHotSort() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [makeDynamicComment(1)],
            total: 1
        )
        api.dynamicCommentsResponses = [
            .success(DynamicCommentPage(items: [makeDynamicComment(2)], page: 1, hasMore: false, total: 1))
        ]

        await viewModel.selectSort(.hot, api: api, cache: cache)

        XCTAssertEqual(viewModel.sort, .hot)
        XCTAssertEqual(api.dynamicCommentsCalls.last?.sort, .hot)
        XCTAssertEqual(viewModel.items.map(\.id), [2])
    }

    func testExpandRepliesLoadsThreadByCommentIDAndCaches() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let preview = makeDynamicComment(
            11,
            rootID: 1,
            author: makeAuthor(uid: 8, nickname: "读者8"),
            content: "预览回复"
        )
        let root = makeDynamicComment(1, replyCount: 3, replies: [preview])
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [root],
            total: 4
        )

        XCTAssertEqual(viewModel.displayedReplies(for: viewModel.items[0]).map(\.id), [11])
        XCTAssertTrue(viewModel.canExpandReplies(for: viewModel.items[0]))

        api.dynamicCommentsResponses = [
            .success(
                DynamicCommentPage(
                    items: [
                        makeDynamicComment(11, rootID: 1),
                        makeDynamicComment(12, rootID: 1)
                    ],
                    page: 1,
                    hasMore: false,
                    total: 2
                )
            )
        ]

        await viewModel.expandReplies(for: viewModel.items[0], api: api, cache: cache)

        let replyQuery = DynamicCommentQuery(
            dynamicID: 501,
            commentID: 1,
            cursor: nil,
            sort: .latest,
            page: 1,
            pageSize: 50
        )
        XCTAssertEqual(api.dynamicCommentsCalls.last, replyQuery)
        XCTAssertEqual(viewModel.displayedReplies(for: viewModel.items[0]).map(\.id), [11, 12])
        XCTAssertFalse(viewModel.canExpandReplies(for: viewModel.items[0]))
        let cached = await cache.dynamicCommentPage(for: replyQuery)
        XCTAssertEqual(cached?.items.map(\.id), [11, 12])
    }

    func testGuestCanViewCommentsAndWritesTriggerLoginGate() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let root = makeDynamicComment(1, content: "评论 1")
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [root],
            total: 1,
            viewerUID: nil
        )

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertFalse(viewModel.items[0].isMine)

        viewModel.openComposer(isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertNil(viewModel.composer)
        XCTAssertEqual(viewModel.pendingAction, .compose)
        XCTAssertTrue(viewModel.hasPendingAction)

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)
        XCTAssertEqual(viewModel.sheetRoute, .composer)
        XCTAssertEqual(viewModel.composer?.mode, .newComment)
        XCTAssertFalse(viewModel.hasPendingAction)
        viewModel.dismissComposer()
        viewModel.setSheetRoute(nil, isAuthenticated: true)

        viewModel.openReply(to: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(
            viewModel.pendingAction,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 1, replyToNickname: "用户7"))
        )

        viewModel.setSheetRoute(nil, isAuthenticated: false)
        XCTAssertNil(viewModel.pendingAction)

        await viewModel.toggleLike(comment: root, rootCommentID: 0, isGuest: true, api: api, cache: cache)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .like(comment: root, rootCommentID: 0))
        XCTAssertTrue(api.toggleDynamicCommentVoteCalls.isEmpty)
        viewModel.setSheetRoute(nil, isAuthenticated: true)

        viewModel.requestDelete(comment: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .delete(comment: root, rootCommentID: 0))
        XCTAssertNil(viewModel.deleteRequest)
        viewModel.setSheetRoute(nil, isAuthenticated: true)

        viewModel.openReport(comment: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(
            viewModel.pendingAction,
            .report(.dynamicComment(dynamicID: 501, commentID: 1, parentID: 0, contentSnapshot: "评论 1"))
        )
        viewModel.setSheetRoute(nil, isAuthenticated: false)
        XCTAssertNil(viewModel.pendingAction)
    }

    func testPublishRootCommentSendsParamsInsertsTopInvalidatesCacheAndDismisses() async throws {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let root = makeDynamicComment(1, content: "旧评论")
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [root],
            total: 1,
            initialCount: 1
        )
        await cache.storeDynamicDetail(makeDynamic(501))
        await cache.storeDynamicFeed(
            DynamicPage(items: [makeDynamic(501)], page: 1, hasMore: false),
            for: .mixed,
            cursor: nil,
            page: 1,
            pageSize: 20
        )
        api.publishDynamicCommentResponses = [.success(PublishedComment(commentID: 9001))]

        viewModel.openComposer(isGuest: false)
        XCTAssertEqual(viewModel.sheetRoute, .composer)
        viewModel.updateComposerText("@")
        viewModel.selectComposerMention(FollowUser(uid: 8, nickname: "小明"))
        viewModel.updateComposerText("@小明 新评论")
        XCTAssertEqual(viewModel.composer?.mentionUIDs, [8])
        var counts: [Int] = []
        viewModel.onCommentCountChanged = { counts.append($0) }

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(
            api.publishDynamicCommentCalls,
            [
                DynamicCommentDraft(
                    dynamicID: 501,
                    content: "@小明 新评论",
                    replyCommentID: 0,
                    mentionUIDs: [8],
                    mediaJSON: nil
                )
            ]
        )
        XCTAssertEqual(viewModel.items.map(\.id), [9001, 1])
        let published = try XCTUnwrap(viewModel.items.first)
        XCTAssertEqual(published.content, "@小明 新评论")
        XCTAssertEqual(published.author.nickname, "我")
        XCTAssertTrue(published.isMine)
        XCTAssertEqual(published.rootCommentID, 0)
        XCTAssertNil(published.replyToCommentID)
        XCTAssertNil(published.replyToNickname)
        XCTAssertEqual(viewModel.commentCount, 2)
        XCTAssertEqual(counts, [2])
        XCTAssertNil(viewModel.composer)
        XCTAssertNil(viewModel.sheetRoute)

        let commentsCached = await cache.dynamicCommentPage(for: DynamicCommentQuery(dynamicID: 501))
        let detailCached = await cache.dynamicDetail(for: 501)
        let feedCached = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        XCTAssertNil(commentsCached)
        XCTAssertNil(detailCached)
        XCTAssertNil(feedCached)
    }

    func testPublishReplyToRootAndReplyToReplySendTargetIDAndUpdateThread() async throws {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let root = makeDynamicComment(1, author: makeAuthor(uid: 7, nickname: "用户7"), content: "根评论")
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [root],
            total: 2,
            initialCount: 2
        )
        api.publishDynamicCommentResponses = [
            .success(PublishedComment(commentID: 9002)),
            .success(PublishedComment(commentID: 9003))
        ]
        var counts: [Int] = []
        viewModel.onCommentCountChanged = { counts.append($0) }

        viewModel.openReply(to: root, rootCommentID: 0, isGuest: false)
        XCTAssertEqual(
            viewModel.composer?.mode,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 1, replyToNickname: "用户7"))
        )
        viewModel.updateComposerText("回复根评论")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishDynamicCommentCalls.first?.replyCommentID, 1)
        XCTAssertEqual(api.publishDynamicCommentCalls.first?.content, "回复根评论")
        var updatedRoot = try XCTUnwrap(viewModel.items.first)
        XCTAssertEqual(updatedRoot.replyCount, 1)
        XCTAssertEqual(updatedRoot.replies.map(\.id), [9002])
        XCTAssertEqual(updatedRoot.replies.first?.rootCommentID, 1)
        XCTAssertEqual(updatedRoot.replies.first?.replyToCommentID, 1)
        XCTAssertEqual(updatedRoot.replies.first?.replyToNickname, "用户7")
        XCTAssertEqual(updatedRoot.replies.first?.isMine, true)
        XCTAssertEqual(viewModel.commentCount, 3)
        XCTAssertEqual(counts.last, 3)

        let firstReply = try XCTUnwrap(updatedRoot.replies.first)
        viewModel.openReply(to: firstReply, rootCommentID: 1, isGuest: false)
        XCTAssertEqual(
            viewModel.composer?.mode,
            .reply(ReplyTarget(rootCommentID: 1, replyToCommentID: 9002, replyToNickname: "我"))
        )
        viewModel.updateComposerText("回复某条回复")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishDynamicCommentCalls.last?.replyCommentID, 9002)
        updatedRoot = try XCTUnwrap(viewModel.items.first)
        XCTAssertEqual(updatedRoot.replyCount, 2)
        XCTAssertEqual(updatedRoot.replies.map(\.id), [9002, 9003])
        XCTAssertEqual(updatedRoot.replies.last?.replyToCommentID, 9002)
        XCTAssertEqual(updatedRoot.replies.last?.replyToNickname, "我")
        XCTAssertEqual(updatedRoot.replies.last?.isMine, true)
        XCTAssertEqual(viewModel.commentCount, 4)
        XCTAssertNil(viewModel.composer)
    }

    func testPublishFailurePreservesInputAndShowsErrorThenRetrySucceeds() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [makeDynamicComment(1)],
            total: 1,
            initialCount: 1
        )
        api.publishDynamicCommentResponses = [
            .failure(APIError.network("offline")),
            .success(PublishedComment(commentID: 9010))
        ]

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("会失败的内容")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.composer?.text, "会失败的内容")
        XCTAssertEqual(viewModel.composer?.isSending, false)
        XCTAssertEqual(viewModel.composer?.errorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertEqual(viewModel.sheetRoute, .composer)
        XCTAssertEqual(viewModel.items.map(\.id), [1])

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishDynamicCommentCalls.count, 2)
        XCTAssertEqual(viewModel.items.map(\.id), [9010, 1])
        XCTAssertNil(viewModel.composer)
        XCTAssertNil(viewModel.sheetRoute)
    }

    func testPublishUnauthorizedShowsLoginPreservesComposerAndResumes() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [makeDynamicComment(1)],
            total: 1,
            initialCount: 1
        )
        api.publishDynamicCommentResponses = [
            .failure(APIError.unauthorized),
            .success(PublishedComment(commentID: 9020))
        ]
        var expired = false

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("失效后保留")
        await viewModel.sendComposer(
            api: api,
            cache: cache,
            author: viewer,
            onUnauthorized: { expired = true }
        )

        XCTAssertTrue(expired)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .compose)
        XCTAssertEqual(viewModel.composer?.text, "失效后保留")
        XCTAssertEqual(viewModel.composer?.errorMessage, "登录已失效，请重新登录")
        XCTAssertEqual(viewModel.composer?.isSending, false)

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.sheetRoute, .composer)
        XCTAssertEqual(viewModel.composer?.text, "失效后保留")
        XCTAssertNil(viewModel.composer?.errorMessage)
        XCTAssertNil(viewModel.pendingAction)

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)
        XCTAssertEqual(viewModel.items.first?.id, 9020)
    }

    func testPublishUploadsMediaForDynamicSceneAndEncodesSiteSchema() async throws {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [makeDynamicComment(1)],
            total: 1,
            initialCount: 1
        )
        let media = UploadedMedia(
            url: URL(string: "https://img.example.test/1.jpg")!,
            resURL: URL(string: "https://cdn.example.test/1.jpg")!,
            resPath: "/uploads/1.jpg",
            storedURL: URL(string: "https://store.example.test/1.jpg")!,
            sourceURL: URL(string: "https://source.example.test/1.jpg")!,
            width: 1600,
            height: 1200,
            resID: "res-1"
        )
        api.uploadImageResponses = [.success(media)]
        api.publishDynamicCommentResponses = [.success(PublishedComment(commentID: 9030))]

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("带图评论")
        await viewModel.addComposerImages([makeImage(width: 80, height: 60)], api: api)

        XCTAssertEqual(api.uploadImageCalls.count, 1)
        XCTAssertEqual(api.uploadImageCalls.first?.scene, .dynamic)

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        let draft = try XCTUnwrap(api.publishDynamicCommentCalls.first)
        let mediaJSON = try XCTUnwrap(draft.mediaJSON)
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(mediaJSON.utf8)) as? [[String: Any]])
        XCTAssertEqual(raw.first?["url"] as? String, "https://img.example.test/1.jpg")
        XCTAssertEqual(raw.first?["res_url"] as? String, "https://cdn.example.test/1.jpg")
        XCTAssertEqual(raw.first?["res_path"] as? String, "/uploads/1.jpg")
        XCTAssertEqual(raw.first?["stored_url"] as? String, "https://store.example.test/1.jpg")
        XCTAssertEqual(raw.first?["source_url"] as? String, "https://source.example.test/1.jpg")
        XCTAssertEqual(raw.first?["width"] as? Int, 1600)
        XCTAssertEqual(raw.first?["height"] as? Int, 1200)
        XCTAssertEqual(raw.first?["res_id"] as? String, "res-1")

        let published = try XCTUnwrap(viewModel.items.first)
        XCTAssertEqual(published.media.map(\.url.absoluteString), ["https://img.example.test/1.jpg"])
        XCTAssertEqual(published.media.first?.width, 1600)
        XCTAssertEqual(published.media.first?.height, 1200)
    }

    func testPublishUsesServerReturnedCommentWhenPresent() async throws {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [makeDynamicComment(1)],
            total: 1,
            initialCount: 1
        )
        let serverComment = Comment(
            id: 9301,
            author: makeAuthor(uid: 42, nickname: "服务端昵称"),
            content: "服务端内容"
        )
        api.publishDynamicCommentResponses = [
            .success(PublishedComment(commentID: 9301, comment: serverComment))
        ]

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("本地内容")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.items.first?.id, 9301)
        XCTAssertEqual(viewModel.items.first?.content, "服务端内容")
        XCTAssertEqual(viewModel.items.first?.author.nickname, "服务端昵称")
        XCTAssertEqual(viewModel.items.first?.isMine, true)
    }

    func testCommentLikeTogglesOptimisticallyUpdatesRepliesRollsBackAndInvalidatesCache() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let reply = makeDynamicComment(11, rootID: 1, likeCount: 0, liked: false)
        let root = makeDynamicComment(1, likeCount: 2, liked: false, replyCount: 1, replies: [reply])
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [root],
            total: 2,
            initialCount: 2
        )
        api.toggleDynamicCommentVoteResponses = [
            .success(CommentLikeResult(liked: true, likeCount: 3)),
            .success(CommentLikeResult(liked: false, likeCount: 2)),
            .success(CommentLikeResult(liked: true, likeCount: 1)),
            .failure(APIError.timeout)
        ]

        await viewModel.toggleLike(
            comment: viewModel.items[0],
            rootCommentID: 0,
            isGuest: false,
            api: api,
            cache: cache
        )

        XCTAssertEqual(api.toggleDynamicCommentVoteCalls, [
            FakeAPIClient.DynamicCommentVoteCall(dynamicID: 501, commentID: 1, like: true)
        ])
        XCTAssertEqual(viewModel.items[0].liked, true)
        XCTAssertEqual(viewModel.items[0].likeCount, 3)
        let cachedAfterFirst = await cache.dynamicCommentPage(for: DynamicCommentQuery(dynamicID: 501))
        XCTAssertNil(cachedAfterFirst)

        await viewModel.toggleLike(
            comment: viewModel.items[0],
            rootCommentID: 0,
            isGuest: false,
            api: api,
            cache: cache
        )
        XCTAssertEqual(api.toggleDynamicCommentVoteCalls.last?.like, false)
        XCTAssertEqual(viewModel.items[0].liked, false)
        XCTAssertEqual(viewModel.items[0].likeCount, 2)

        await viewModel.toggleLike(
            comment: viewModel.items[0].replies[0],
            rootCommentID: 1,
            isGuest: false,
            api: api,
            cache: cache
        )
        XCTAssertEqual(api.toggleDynamicCommentVoteCalls.last, FakeAPIClient.DynamicCommentVoteCall(
            dynamicID: 501,
            commentID: 11,
            like: true
        ))
        XCTAssertEqual(viewModel.items[0].replies[0].liked, true)
        XCTAssertEqual(viewModel.items[0].replies[0].likeCount, 1)

        await viewModel.toggleLike(
            comment: viewModel.items[0],
            rootCommentID: 0,
            isGuest: false,
            api: api,
            cache: cache
        )
        XCTAssertEqual(viewModel.items[0].liked, false)
        XCTAssertEqual(viewModel.items[0].likeCount, 2)
        XCTAssertEqual(viewModel.feedbackMessage, "请求超时，请稍后重试")
    }

    func testCommentLikeUnauthorizedRollsBackShowsLoginAndResumes() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let root = makeDynamicComment(1, likeCount: 2, liked: false)
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [root],
            total: 1,
            initialCount: 1
        )
        api.toggleDynamicCommentVoteResponses = [
            .failure(APIError.unauthorized),
            .success(CommentLikeResult(liked: true, likeCount: 3))
        ]
        var expired = false

        await viewModel.toggleLike(
            comment: root,
            rootCommentID: 0,
            isGuest: false,
            api: api,
            cache: cache,
            onUnauthorized: { expired = true }
        )

        XCTAssertTrue(expired)
        XCTAssertEqual(viewModel.items[0].liked, false)
        XCTAssertEqual(viewModel.items[0].likeCount, 2)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .like(comment: root, rootCommentID: 0))
        XCTAssertEqual(viewModel.feedbackMessage, "登录已失效，请重新登录")

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.items[0].liked, true)
        XCTAssertEqual(viewModel.items[0].likeCount, 3)
        XCTAssertNil(viewModel.pendingAction)
        XCTAssertNil(viewModel.sheetRoute)
    }

    func testDeleteOwnRootCommentRemovesFromListUpdatesCountInvalidatesCacheAndSendsParams() async throws {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let mine = makeDynamicComment(1, author: viewer, content: "我的评论")
        let other = makeDynamicComment(2, author: makeAuthor(uid: 9, nickname: "读者9"), content: "别人的评论")
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [mine, other],
            total: 2,
            initialCount: 2
        )
        await cache.storeDynamicDetail(makeDynamic(501))
        await cache.storeDynamicFeed(
            DynamicPage(items: [makeDynamic(501)], page: 1, hasMore: false),
            for: .mixed,
            cursor: nil,
            page: 1,
            pageSize: 20
        )
        api.deleteDynamicCommentResponses = [.success]
        var counts: [Int] = []
        viewModel.onCommentCountChanged = { counts.append($0) }

        viewModel.requestDelete(comment: viewModel.items[0], rootCommentID: 0, isGuest: false)
        let deleteRequest = try XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(deleteRequest, api: api, cache: cache)

        XCTAssertEqual(api.deleteDynamicCommentCalls, [
            FakeAPIClient.DeleteDynamicCommentCall(dynamicID: 501, commentID: 1)
        ])
        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertEqual(viewModel.commentCount, 1)
        XCTAssertEqual(counts, [1])
        XCTAssertNil(viewModel.deleteRequest)
        let commentsCached = await cache.dynamicCommentPage(for: DynamicCommentQuery(dynamicID: 501))
        let detailCached = await cache.dynamicDetail(for: 501)
        let feedCached = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        XCTAssertNil(commentsCached)
        XCTAssertNil(detailCached)
        XCTAssertNil(feedCached)
    }

    func testDeleteReplyRemovesFromRootAndUpdatesReplyCount() async throws {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let mineReply = makeDynamicComment(11, rootID: 1, author: viewer, content: "我的回复")
        let root = makeDynamicComment(1, author: makeAuthor(uid: 7), content: "根评论", replyCount: 1, replies: [mineReply])
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [root],
            total: 2,
            initialCount: 2
        )
        api.deleteDynamicCommentResponses = [.success]

        viewModel.requestDelete(comment: viewModel.items[0].replies[0], rootCommentID: 1, isGuest: false)
        let request = try XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(request, api: api, cache: cache)

        XCTAssertEqual(api.deleteDynamicCommentCalls, [
            FakeAPIClient.DeleteDynamicCommentCall(dynamicID: 501, commentID: 11)
        ])
        XCTAssertEqual(viewModel.items.count, 1)
        XCTAssertEqual(viewModel.items[0].replyCount, 0)
        XCTAssertTrue(viewModel.items[0].replies.isEmpty)
        XCTAssertEqual(viewModel.commentCount, 1)
    }

    func testDeleteFailureKeepsCommentAndShowsFeedback() async throws {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let mine = makeDynamicComment(1, author: viewer, isMine: true)
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [mine],
            total: 1,
            initialCount: 1
        )
        api.deleteDynamicCommentResponses = [.failure(APIError.business(code: 1000, message: ""))]

        viewModel.requestDelete(comment: viewModel.items[0], rootCommentID: 0, isGuest: false)
        let request = try XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(request, api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.feedbackMessage, "没有权限访问或者内容已删除")
        XCTAssertFalse(viewModel.isDeleting)
    }

    func testGuestDeleteRequestEntersLoginGateAndResumesAfterLogin() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let mine = makeDynamicComment(1, author: viewer, isMine: true)
        let viewModel = await loadedViewModel(
            api: api,
            cache: cache,
            items: [mine],
            total: 1,
            initialCount: 1,
            viewerUID: nil
        )

        viewModel.requestDelete(comment: viewModel.items[0], rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .delete(comment: viewModel.items[0], rootCommentID: 0))
        XCTAssertNil(viewModel.deleteRequest)

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.deleteRequest?.comment.id, 1)
        XCTAssertEqual(viewModel.deleteRequest?.rootCommentID, 0)
        XCTAssertNil(viewModel.sheetRoute)
    }

    func testReportTargetsMapDynamicCommentAndDynamicIDs() {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let root = makeDynamicComment(1, content: "根评论")
        let reply = makeDynamicComment(11, rootID: 1, content: "回复")
        let viewModel = DynamicCommentsViewModel(dynamicID: 501)

        XCTAssertEqual(
            viewModel.reportTarget(for: root, rootCommentID: 0),
            .dynamicComment(dynamicID: 501, commentID: 1, parentID: 0, contentSnapshot: "根评论")
        )
        XCTAssertEqual(
            viewModel.reportTarget(for: reply, rootCommentID: 1),
            .dynamicComment(dynamicID: 501, commentID: 11, parentID: 1, contentSnapshot: "回复")
        )
        let commentFields = viewModel.reportTarget(for: reply, rootCommentID: 1).fields
        XCTAssertEqual(commentFields.targetType, "dynamic_comment")
        XCTAssertEqual(commentFields.targetID, 11)
        XCTAssertEqual(commentFields.parentID, 1)
        XCTAssertEqual(commentFields.dynamicID, 501)
        XCTAssertEqual(commentFields.contentSnapshot, "回复")

        let dynamicTarget = ReportTarget.dynamic(dynamicID: 501, contentSnapshot: "动态正文")
        let dynamicFields = dynamicTarget.fields
        XCTAssertEqual(dynamicFields.targetType, "dynamic")
        XCTAssertEqual(dynamicFields.targetID, 501)
        XCTAssertEqual(dynamicFields.dynamicID, 501)
        XCTAssertEqual(dynamicFields.contentSnapshot, "动态正文")

        viewModel.openReport(target: dynamicTarget, isGuest: false)
        XCTAssertEqual(viewModel.sheetRoute, .report(dynamicTarget))
        viewModel.openReport(target: dynamicTarget, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .report(dynamicTarget))
        _ = api
        _ = cache
    }

    func testFocusCommentIDHighlightsMatchingCommentAfterLoad() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let reply = makeDynamicComment(11, rootID: 1, content: "目标回复")
        let root = makeDynamicComment(1, content: "根评论", replyCount: 1, replies: [reply])
        api.dynamicCommentsResponses = [
            .success(DynamicCommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]
        let viewModel = DynamicCommentsViewModel(dynamicID: 501, focusCommentID: 11)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.highlightedCommentID, 11)

        viewModel.applyFocusCommentID(1)
        XCTAssertEqual(viewModel.highlightedCommentID, 1)
    }

    private func loadedViewModel(
        api: FakeAPIClient,
        cache: CommunityCache,
        items: [Comment],
        total: Int? = nil,
        hasMore: Bool = false,
        nextCursor: String? = nil,
        initialCount: Int? = nil,
        viewerUID: Int? = 42
    ) async -> DynamicCommentsViewModel {
        api.dynamicCommentsResponses = [
            .success(
                DynamicCommentPage(
                    items: items,
                    page: 1,
                    hasMore: hasMore,
                    total: total,
                    nextCursor: nextCursor
                )
            )
        ]
        let viewModel = DynamicCommentsViewModel(dynamicID: 501, initialCommentCount: initialCount)
        viewModel.applyViewerUID(viewerUID)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        return viewModel
    }

    private func makeImage(width: Int, height: Int) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height))
        return renderer.image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }
}
