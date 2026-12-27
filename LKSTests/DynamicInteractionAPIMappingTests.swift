import XCTest
@testable import LKS

final class DynamicInteractionAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testDynamicCommentsSendsContractAndMapsCursorPageWithReplies() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "tid": 101,
                    "content": "根评论内容",
                    "created_at": "2026-12-27 10:00:00",
                    "user": {
                      "uid": 7,
                      "nickname": "星野",
                      "avatar": "https://img.example.test/a.png",
                      "level": {"name": "平民", "level": 2}
                    },
                    "likes": 4,
                    "liked": 1,
                    "reply_count": 2,
                    "is_mine": 1,
                    "media_json": "[{\\"url\\":\\"https://img.example.test/c1.jpg\\",\\"width\\":800,\\"height\\":600}]",
                    "reply_preview": [
                      {
                        "rid": 102,
                        "content": "回复内容",
                        "created_at": 1766800000,
                        "user": {"uid": 8, "nickname": "读者8"},
                        "reply_to_user": {"uid": 7, "nickname": "星野"},
                        "like_count": 1
                      }
                    ]
                  },
                  {
                    "comment_id": 103,
                    "content": "另一条评论",
                    "publish_time": "2026-12-27 11:00:00",
                    "author": {"uid": 9, "nickname": "读者9"},
                    "stats": {"like_count": 2},
                    "interaction_state": {"liked": 1},
                    "isMine": 0
                  }
                ],
                "page_info": {"cur": 1, "size": 2, "count": 5, "has_next": 1},
                "next_cursor": "cursor-1"
              }
            }
            """)
        }
        let client = makeClient(securityKey: "comment-key")

        let page = try await client.dynamicComments(DynamicCommentQuery(dynamicID: 501, pageSize: 20))

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/dynamic/get-comments-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["dynamic_id"] as? Int, 501)
        XCTAssertEqual(body["comment_id"] as? Int, 0)
        XCTAssertEqual(body["cursor"] as? String, "")
        XCTAssertEqual(body["sort"] as? String, "latest")
        XCTAssertEqual(body["page_size"] as? Int, 20)
        XCTAssertEqual(body["pageSize"] as? Int, 20)
        XCTAssertEqual(body["security_key"] as? String, "comment-key")

        XCTAssertEqual(page.page, 1)
        XCTAssertEqual(page.hasMore, true)
        XCTAssertEqual(page.total, 5)
        XCTAssertEqual(page.nextCursor, "cursor-1")

        let first = try XCTUnwrap(page.items.first)
        XCTAssertEqual(first.id, 101)
        XCTAssertEqual(first.author.uid, 7)
        XCTAssertEqual(first.author.nickname, "星野")
        XCTAssertEqual(first.author.avatarURL, URL(string: "https://img.example.test/a.png"))
        XCTAssertEqual(first.author.levelName, "平民")
        XCTAssertEqual(first.author.level, 2)
        XCTAssertEqual(first.content, "根评论内容")
        XCTAssertEqual(first.likeCount, 4)
        XCTAssertTrue(first.liked)
        XCTAssertEqual(first.replyCount, 2)
        XCTAssertTrue(first.isMine)
        XCTAssertEqual(first.media.map(\.url.absoluteString), ["https://img.example.test/c1.jpg"])
        XCTAssertEqual(first.media.first?.width, 800)
        XCTAssertEqual(first.media.first?.height, 600)
        XCTAssertNotNil(first.publishedAt)

        let reply = try XCTUnwrap(first.replies.first)
        XCTAssertEqual(reply.id, 102)
        XCTAssertEqual(reply.content, "回复内容")
        XCTAssertEqual(reply.author.uid, 8)
        XCTAssertEqual(reply.author.nickname, "读者8")
        XCTAssertEqual(reply.replyToNickname, "星野")
        XCTAssertEqual(reply.likeCount, 1)
        XCTAssertNotNil(reply.publishedAt)

        let second = try XCTUnwrap(page.items.last)
        XCTAssertEqual(second.id, 103)
        XCTAssertEqual(second.likeCount, 2)
        XCTAssertTrue(second.liked)
        XCTAssertFalse(second.isMine)
    }

    func testDynamicCommentsReplyQueryHotCursorAndGuestOmitsKey() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "items": [],
                "has_more": 0
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.dynamicComments(
            DynamicCommentQuery(
                dynamicID: 501,
                commentID: 101,
                cursor: "cursor-1",
                sort: .hot,
                pageSize: 10
            )
        )

        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["dynamic_id"] as? Int, 501)
        XCTAssertEqual(body["comment_id"] as? Int, 101)
        XCTAssertEqual(body["cursor"] as? String, "cursor-1")
        XCTAssertEqual(body["sort"] as? String, "hot")
        XCTAssertEqual(body["page_size"] as? Int, 10)
        XCTAssertEqual(body["pageSize"] as? Int, 10)
        XCTAssertNil(body["security_key"])
        XCTAssertTrue(page.items.isEmpty)
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
    }

    func testPublishDynamicCommentSendsContractAndMapsResponses() async throws {
        var requests: [CapturedRequest] = []
        var responseIndex = 0
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            responseIndex += 1
            switch responseIndex {
            case 1:
                return Self.response(json: """
                {
                  "code": 0,
                  "data": {
                    "comment": {
                      "tid": 201,
                      "content": "新评论",
                      "user": {"uid": 42, "nickname": "我"},
                      "created_at": "2026-12-27 12:00:00"
                    }
                  }
                }
                """)
            case 2:
                return Self.response(json: """
                {
                  "code": 0,
                  "data": {
                    "reply": {
                      "rid": 202,
                      "content": "回复",
                      "user": {"uid": 42, "nickname": "我"}
                    }
                  }
                }
                """)
            default:
                return Self.response(json: """
                {"code": 0, "data": {"comment_id": 203}}
                """)
            }
        }
        let client = makeClient(securityKey: "pub-key")

        let root = try await client.publishDynamicComment(
            DynamicCommentDraft(dynamicID: 501, content: "新评论")
        )
        let reply = try await client.publishDynamicComment(
            DynamicCommentDraft(
                dynamicID: 501,
                content: "回复",
                replyCommentID: 101,
                mentionUIDs: [7, 8],
                mediaJSON: "[{\"url\":\"https://img.example.test/1.jpg\"}]"
            )
        )
        _ = try await client.publishDynamicComment(
            DynamicCommentDraft(dynamicID: 501, content: "仅 ID")
        )

        XCTAssertEqual(requests.map(\.path), Array(repeating: "/api/pc-proxy/api/dynamic/publish-comment-v1", count: 3))
        let rootBody = requests[0].body
        XCTAssertEqual(rootBody["dynamic_id"] as? Int, 501)
        XCTAssertEqual(rootBody["content"] as? String, "新评论")
        XCTAssertEqual(rootBody["reply_comment_id"] as? Int, 0)
        XCTAssertEqual(rootBody["media_json"] as? String, "[]")
        XCTAssertNil(rootBody["mention_uids"])
        XCTAssertEqual(rootBody["security_key"] as? String, "pub-key")

        let replyBody = requests[1].body
        XCTAssertEqual(replyBody["reply_comment_id"] as? Int, 101)
        XCTAssertEqual(replyBody["mention_uids"] as? [Int], [7, 8])
        XCTAssertEqual(
            replyBody["media_json"] as? String,
            "[{\"url\":\"https://img.example.test/1.jpg\"}]"
        )

        XCTAssertEqual(root.commentID, 201)
        XCTAssertEqual(root.comment?.id, 201)
        XCTAssertEqual(root.comment?.content, "新评论")
        XCTAssertEqual(root.comment?.author.nickname, "我")
        XCTAssertEqual(reply.commentID, 202)
        XCTAssertEqual(reply.comment?.id, 202)

        let idOnly = try await client.publishDynamicComment(
            DynamicCommentDraft(dynamicID: 501, content: "仅 ID")
        )
        XCTAssertEqual(idOnly.commentID, 203)
        XCTAssertNil(idOnly.comment)
    }

    func testToggleDynamicLikeAndFavoriteMapResponsesAndActions() async throws {
        var requests: [CapturedRequest] = []
        var responseIndex = 0
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            responseIndex += 1
            switch responseIndex {
            case 1:
                return Self.response(json: """
                {"code": 0, "data": {"liked": 1, "like_count": 6}}
                """)
            case 2:
                return Self.response(json: """
                {"code": 0, "data": {"is_liked": 0, "likes": 5}}
                """)
            case 3:
                return Self.response(json: """
                {"code": 0, "data": {"favorited": 1, "favorite_count": 3}}
                """)
            default:
                return Self.response(json: """
                {"code": 0, "data": {"is_favorited": 0, "favorites": 2}}
                """)
            }
        }
        let client = makeClient(securityKey: "act-key")

        let expectedLike = try await client.toggleDynamicLike(dynamicID: 501, like: true)
        let unliked = try await client.toggleDynamicLike(dynamicID: 501, like: false)
        let favorited = try await client.toggleDynamicFavorite(dynamicID: 501, favorite: true)
        let unfavorited = try await client.toggleDynamicFavorite(dynamicID: 501, favorite: false)

        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/dynamic/toggle-like-v1")
        XCTAssertEqual(requests[0].body["dynamic_id"] as? Int, 501)
        XCTAssertEqual(requests[0].body["act"] as? String, "like")
        XCTAssertEqual(requests[0].body["security_key"] as? String, "act-key")
        XCTAssertEqual(expectedLike, DynamicLikeResult(liked: true, likeCount: 6))

        XCTAssertEqual(requests[1].body["act"] as? String, "unlike")
        XCTAssertEqual(unliked, DynamicLikeResult(liked: false, likeCount: 5))

        XCTAssertEqual(requests[2].path, "/api/pc-proxy/api/dynamic/toggle-favorite-v1")
        XCTAssertEqual(requests[2].body["dynamic_id"] as? Int, 501)
        XCTAssertEqual(requests[2].body["act"] as? String, "favorite")
        XCTAssertEqual(favorited, DynamicFavoriteResult(favorited: true, favoriteCount: 3))

        XCTAssertEqual(requests[3].body["act"] as? String, "unfavorite")
        XCTAssertEqual(unfavorited, DynamicFavoriteResult(favorited: false, favoriteCount: 2))
    }

    func testToggleDynamicCommentVoteDeleteCommentAndDeleteDynamicSendContract() async throws {
        var requests: [CapturedRequest] = []
        var responseIndex = 0
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            responseIndex += 1
            switch responseIndex {
            case 1:
                return Self.response(json: """
                {"code": 0, "data": {"liked": 1, "like_count": 8}}
                """)
            case 2:
                return Self.response(json: """
                {"code": 0, "data": {"is_liked": 0, "likes": 7}}
                """)
            default:
                return Self.response(json: "{\"code\": 0, \"data\": {\"deleted\": 1}}")
            }
        }
        let client = makeClient(securityKey: "vote-key")

        let liked = try await client.toggleDynamicCommentVote(dynamicID: 501, commentID: 101, like: true)
        let unliked = try await client.toggleDynamicCommentVote(dynamicID: 501, commentID: 101, like: false)
        try await client.deleteDynamicComment(dynamicID: 501, commentID: 102)
        try await client.deleteDynamic(dynamicID: 501)

        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/dynamic/toggle-comment-vote-v1")
        XCTAssertEqual(requests[0].body["dynamic_id"] as? Int, 501)
        XCTAssertEqual(requests[0].body["comment_id"] as? Int, 101)
        XCTAssertEqual(requests[0].body["act"] as? String, "like")
        XCTAssertEqual(requests[0].body["security_key"] as? String, "vote-key")
        XCTAssertEqual(liked, CommentLikeResult(liked: true, likeCount: 8))

        XCTAssertEqual(requests[1].body["act"] as? String, "unlike")
        XCTAssertEqual(unliked, CommentLikeResult(liked: false, likeCount: 7))

        XCTAssertEqual(requests[2].path, "/api/pc-proxy/api/dynamic/delete-comment-v1")
        XCTAssertEqual(requests[2].body["dynamic_id"] as? Int, 501)
        XCTAssertEqual(requests[2].body["comment_id"] as? Int, 102)
        XCTAssertEqual(requests[2].body["security_key"] as? String, "vote-key")

        XCTAssertEqual(requests[3].path, "/api/pc-proxy/api/dynamic/delete-dynamic-v1")
        XCTAssertEqual(requests[3].body["dynamic_id"] as? Int, 501)
        XCTAssertEqual(requests[3].body["security_key"] as? String, "vote-key")
    }

    private func makeClient(securityKey: String? = nil) -> BFFAPIClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return BFFAPIClient(
            baseURL: URL(string: "https://main.example.test/api/pc-proxy")!,
            commentBaseURL: URL(string: "https://comment.example.test/pc-comment-proxy")!,
            session: URLSession(configuration: config),
            sessionProvider: StaticSessionProvider(key: securityKey)
        )
    }

    private struct CapturedRequest {
        let host: String?
        let path: String?
        let body: [String: Any]
    }

    private static func capture(_ request: URLRequest) throws -> CapturedRequest {
        CapturedRequest(
            host: request.url?.host,
            path: request.url?.path,
            body: try bodyJSON(request)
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
