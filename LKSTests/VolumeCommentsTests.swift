import XCTest
@testable import LKS

@MainActor
final class VolumeCommentsTests: XCTestCase {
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

    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testCoordinatorReusesViewModelWithinVolumeAndReloadsAcrossVolumes() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 9, title: "第一卷")], hasNext: false))
        ]
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1, content: "第一卷评论")], page: 1, hasMore: false, total: 1)),
            .success(CommentPage(items: [comment(id: 2, content: "第二卷评论")], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let coordinator = VolumeCommentsCoordinator(bookID: 1338)

        coordinator.selectVolume(9)
        await coordinator.loadIfNeeded(api: api, cache: cache)
        let firstViewModel = coordinator.currentViewModel

        XCTAssertEqual(coordinator.currentViewModel?.items.map(\.id), [1])
        XCTAssertEqual(api.bookCommentsCalls.count, 1)
        XCTAssertEqual(api.bookCommentsCalls.first?.scope, .volume(volumeID: 9))
        XCTAssertEqual(api.bookCommentsCalls.first?.bookID, 1338)

        coordinator.selectVolume(9)
        await coordinator.loadIfNeeded(api: api, cache: cache)

        XCTAssertTrue(coordinator.currentViewModel === firstViewModel)
        XCTAssertEqual(coordinator.currentViewModel?.items.map(\.id), [1])
        XCTAssertEqual(api.bookCommentsCalls.count, 1)

        coordinator.selectVolume(10)
        await coordinator.loadIfNeeded(api: api, cache: cache)

        XCTAssertFalse(coordinator.currentViewModel === firstViewModel)
        XCTAssertEqual(coordinator.currentViewModel?.items.map(\.id), [2])
        XCTAssertEqual(api.bookCommentsCalls.count, 2)
        XCTAssertEqual(api.bookCommentsCalls.last?.scope, .volume(volumeID: 10))

        coordinator.selectVolume(9)
        await coordinator.loadIfNeeded(api: api, cache: cache)

        XCTAssertTrue(coordinator.currentViewModel === firstViewModel)
        XCTAssertEqual(coordinator.currentViewModel?.items.map(\.id), [1])
        XCTAssertEqual(api.bookCommentsCalls.map(\.scope), [.volume(volumeID: 9), .volume(volumeID: 10)])
    }

    func testCoordinatorResolvesTitlesFromAllVolumePagesAndCachesThem() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
            .success(VolumePage(
                volumes: [Volume(id: 9, title: "第一卷 初遇")],
                hasNext: true
            )),
            .success(VolumePage(
                volumes: [Volume(id: 10, title: "第二卷 远行")],
                hasNext: false
            ))
        ]
        api.bookCommentsResponses = [
            .success(CommentPage(items: [], page: 1, hasMore: false, total: 0)),
            .success(CommentPage(items: [], page: 1, hasMore: false, total: 0))
        ]
        let cache = CommunityCache()
        let coordinator = VolumeCommentsCoordinator(bookID: 1338)

        coordinator.selectVolume(9)
        XCTAssertEqual(coordinator.displayTitle, "本卷评论")

        await coordinator.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(coordinator.displayTitle, "第一卷 初遇")
        XCTAssertEqual(api.bookVolumesCallCount, 2)

        coordinator.selectVolume(10)
        XCTAssertEqual(coordinator.displayTitle, "第二卷 远行")

        await coordinator.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(coordinator.displayTitle, "第二卷 远行")
        XCTAssertEqual(api.bookVolumesCallCount, 2)
        XCTAssertEqual(api.bookCommentsCalls.map(\.scope), [.volume(volumeID: 9), .volume(volumeID: 10)])

        coordinator.selectVolume(99)
        XCTAssertEqual(coordinator.displayTitle, "本卷评论")
    }

    func testCoordinatorFallsBackWhenVolumeListFailsAndRetriesOnNextOpen() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
            .failure(APIError.network("断网")),
            .success(VolumePage(volumes: [Volume(id: 9, title: "第一卷")], hasNext: false))
        ]
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1)], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let coordinator = VolumeCommentsCoordinator(bookID: 1338)

        coordinator.selectVolume(9)
        await coordinator.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(coordinator.displayTitle, "本卷评论")
        XCTAssertEqual(coordinator.currentViewModel?.items.map(\.id), [1])
        XCTAssertEqual(api.bookVolumesCallCount, 1)

        await coordinator.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(coordinator.displayTitle, "第一卷")
        XCTAssertEqual(api.bookVolumesCallCount, 2)
        XCTAssertEqual(api.bookCommentsCalls.count, 1)
    }

    func testNewCoordinatorForSameVolumeUsesCommunityCache() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 9, title: "第一卷")], hasNext: false)),
            .success(VolumePage(volumes: [Volume(id: 9, title: "第一卷")], hasNext: false))
        ]
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1, content: "缓存评论")], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()

        let first = VolumeCommentsCoordinator(bookID: 1338)
        first.selectVolume(9)
        await first.loadIfNeeded(api: api, cache: cache)

        let second = VolumeCommentsCoordinator(bookID: 1338)
        second.selectVolume(9)
        await second.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(second.currentViewModel?.items.map(\.id), [1])
        XCTAssertEqual(second.displayTitle, "第一卷")
        XCTAssertEqual(api.bookCommentsCalls.count, 1)
    }

    func testVolumeCommentRequestsSendVolumeIDAndZeroChapterID() async throws {
        var requests: [(path: String?, body: [String: Any])] = []
        MockURLProtocol.handler = { request in
            requests.append((request.url?.path, try Self.bodyJSON(request)))
            switch request.url?.path {
            case "/pc-comment-proxy/api/new-content-read/get-book-comments":
                return Self.response(json: """
                {"code": 0, "data": {"list": [], "page_info": {"cur": 1, "size": 20, "count": 0, "has_next": 0}}}
                """)
            case "/api/pc-proxy/api/discuss/like-book-comment":
                return Self.response(json: """
                {"code": 0, "data": {"liked": 1, "like_count": 1}}
                """)
            default:
                return Self.response(json: """
                {"code": 0, "data": {}}
                """)
            }
        }
        let client = makeClient(securityKey: "secret-key")

        _ = try await client.bookComments(
            query: CommentQuery(scope: .volume(volumeID: 9), bookID: 1338, page: 2, pageSize: 20, sort: .latest)
        )
        _ = try await client.likeBookComment(
            bookID: 1338,
            scope: .volume(volumeID: 9),
            commentID: 11,
            like: true
        )
        try await client.deleteBookComment(
            bookID: 1338,
            scope: .volume(volumeID: 9),
            commentID: 11,
            rootCommentID: 0
        )

        XCTAssertEqual(requests.count, 3)
        let commentsBody = requests[0].body
        XCTAssertEqual(commentsBody["book_id"] as? Int, 1338)
        XCTAssertEqual(commentsBody["volume_id"] as? Int, 9)
        XCTAssertEqual(commentsBody["chapter_id"] as? Int, 0)
        XCTAssertEqual(commentsBody["view"] as? String, "")
        XCTAssertEqual(commentsBody["comment_id"] as? Int, 0)
        XCTAssertEqual(commentsBody["page"] as? Int, 2)
        XCTAssertEqual(commentsBody["pageSize"] as? Int, 20)
        XCTAssertEqual(commentsBody["comment_sort"] as? String, "latest")
        XCTAssertEqual(commentsBody["rating_filter"] as? String, "all")
        XCTAssertEqual(commentsBody["include_user_interactions"] as? Int, 1)
        XCTAssertEqual(commentsBody["security_key"] as? String, "secret-key")

        let likeBody = requests[1].body
        XCTAssertEqual(likeBody["book_id"] as? Int, 1338)
        XCTAssertEqual(likeBody["volume_id"] as? Int, 9)
        XCTAssertEqual(likeBody["chapter_id"] as? Int, 0)
        XCTAssertEqual(likeBody["comment_id"] as? Int, 11)
        XCTAssertEqual(likeBody["root_comment_id"] as? Int, 0)
        XCTAssertEqual(likeBody["act"] as? String, "like")

        let deleteBody = requests[2].body
        XCTAssertEqual(deleteBody["book_id"] as? Int, 1338)
        XCTAssertEqual(deleteBody["volume_id"] as? Int, 9)
        XCTAssertEqual(deleteBody["chapter_id"] as? Int, 0)
        XCTAssertEqual(deleteBody["comment_id"] as? Int, 11)
        XCTAssertEqual(deleteBody["root_comment_id"] as? Int, 0)
    }

    func testVolumeViewModelPublishReplyLikeDeleteAndReportUseVolumeScope() async {
        let api = FakeAPIClient()
        let root = comment(id: 1, content: "根评论", likeCount: 2)
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]
        api.publishCommentResponses = [
            .success(PublishedComment(commentID: 9001)),
            .success(PublishedComment(commentID: 9002))
        ]
        api.likeCommentResponses = [.success(CommentLikeResult(liked: true, likeCount: 3))]
        api.deleteCommentResponses = [.success]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338, scope: .volume(volumeID: 9))

        await viewModel.loadIfNeeded(api: api, cache: cache)

        let query = CommentQuery(scope: .volume(volumeID: 9), bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        let cachedBefore = await cache.commentPage(for: query)
        XCTAssertNotNil(cachedBefore)
        XCTAssertEqual(api.bookCommentsCalls.first?.scope, .volume(volumeID: 9))
        XCTAssertEqual(api.bookCommentsCalls.first?.bookID, 1338)

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("本卷新评论")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishCommentCalls.first?.scope, .volume(volumeID: 9))
        XCTAssertEqual(api.publishCommentCalls.first?.bookID, 1338)
        XCTAssertEqual(viewModel.items.map(\.id), [9001, 1])
        let cachedAfterPublish = await cache.commentPage(for: query)
        XCTAssertNil(cachedAfterPublish)

        viewModel.openReply(to: root, rootCommentID: 0, isGuest: false)
        viewModel.updateComposerText("本卷回复")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishCommentCalls.last?.scope, .volume(volumeID: 9))
        XCTAssertEqual(api.publishCommentCalls.last?.rootCommentID, 1)
        XCTAssertEqual(viewModel.items.first(where: { $0.id == 1 })?.replyCount, 1)

        await viewModel.toggleLike(comment: root, rootCommentID: 0, isGuest: false, api: api, cache: cache)

        XCTAssertEqual(
            api.likeCommentCalls.first,
            FakeAPIClient.LikeCommentCall(bookID: 1338, scope: .volume(volumeID: 9), commentID: 1, like: true)
        )
        XCTAssertEqual(viewModel.items.first(where: { $0.id == 1 })?.liked, true)

        let target = viewModel.reportTarget(for: root, rootCommentID: 0)
        XCTAssertEqual(target.fields.targetType, "book_comment")
        XCTAssertEqual(target.fields.bookID, 1338)
        XCTAssertEqual(target.fields.volumeID, 9)
        XCTAssertEqual(target.fields.targetID, 1)
        XCTAssertEqual(target.fields.parentID, 0)
        XCTAssertEqual(target.fields.contentSnapshot, "根评论")

        viewModel.requestDelete(comment: root, rootCommentID: 0, isGuest: false)
        let request = try? XCTUnwrap(viewModel.deleteRequest)
        await viewModel.delete(request!, api: api, cache: cache)

        XCTAssertEqual(
            api.deleteCommentCalls,
            [FakeAPIClient.DeleteCommentCall(bookID: 1338, scope: .volume(volumeID: 9), commentID: 1, rootCommentID: 0)]
        )
        XCTAssertEqual(viewModel.items.map(\.id), [9001])
    }

    func testVolumeViewModelRefreshBypassesCache() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [comment(id: 1)], page: 1, hasMore: false, total: 1)),
            .success(CommentPage(items: [comment(id: 2)], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338, scope: .volume(volumeID: 9))

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [2])
        XCTAssertEqual(api.bookCommentsCalls.count, 2)

        let cached = BookCommentsViewModel(bookID: 1338, scope: .volume(volumeID: 9))
        await cached.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(cached.items.map(\.id), [2])
        XCTAssertEqual(api.bookCommentsCalls.count, 2)
    }

    func testGuestWriteActionsInVolumeCommentsTriggerLoginGateAndResume() async {
        let api = FakeAPIClient()
        let root = comment(id: 1, content: "根评论")
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]
        api.publishCommentResponses = [.success(PublishedComment(commentID: 9001))]
        api.likeCommentResponses = [.success(CommentLikeResult(liked: true, likeCount: 1))]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338, scope: .volume(volumeID: 9))
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.openComposer(isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .compose)
        XCTAssertNil(viewModel.composer)

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)
        XCTAssertEqual(viewModel.sheetRoute, .composer)
        XCTAssertEqual(viewModel.composer?.mode, .newComment)
        viewModel.updateComposerText("登录后发表")
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)
        XCTAssertEqual(api.publishCommentCalls.first?.scope, .volume(volumeID: 9))

        await viewModel.toggleLike(comment: root, rootCommentID: 0, isGuest: true, api: api, cache: cache)
        XCTAssertTrue(api.likeCommentCalls.isEmpty)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .like(comment: root, rootCommentID: 0))

        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)
        XCTAssertEqual(api.likeCommentCalls.first?.scope, .volume(volumeID: 9))
        XCTAssertEqual(viewModel.items.first(where: { $0.id == 1 })?.liked, true)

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

        viewModel.requestDelete(comment: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .delete(comment: root, rootCommentID: 0))
        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)
        XCTAssertEqual(viewModel.deleteRequest?.comment.id, 1)
        viewModel.dismissDeleteRequest()

        let expectedTarget = ReportTarget.bookComment(
            bookID: 1338,
            volumeID: 9,
            commentID: 1,
            parentID: 0,
            contentSnapshot: "根评论"
        )
        viewModel.openReport(comment: root, rootCommentID: 0, isGuest: true)
        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .report(expectedTarget))
        await viewModel.resumePendingAction(api: api, cache: cache, author: viewer)
        XCTAssertEqual(viewModel.sheetRoute, .report(expectedTarget))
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

    private func makeClient(securityKey: String? = nil) -> BFFAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return BFFAPIClient(
            baseURL: URL(string: "https://main.example.test/api/pc-proxy")!,
            commentBaseURL: URL(string: "https://comment.example.test/pc-comment-proxy")!,
            session: URLSession(configuration: configuration),
            sessionProvider: StaticSessionProvider(key: securityKey)
        )
    }

    private static func bodyJSON(_ request: URLRequest) throws -> [String: Any] {
        var data = request.httpBody
        if data == nil, let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 4096)
            var collected = Data()
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                guard count > 0 else {
                    break
                }
                collected.append(buffer, count: count)
            }
            data = collected
        }
        let unwrapped = try XCTUnwrap(data)
        let object = try JSONSerialization.jsonObject(with: unwrapped)
        return try XCTUnwrap(object as? [String: Any])
    }

    private static func response(json: String, statusCode: Int = 200) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(
            url: URL(string: "https://main.example.test")!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, Data(json.utf8))
    }
}
