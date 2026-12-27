import Foundation
import XCTest
@testable import LKS

@MainActor
final class CommunityAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testBookCommentsUsesCommentProxyAndOneBasedPagination() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "comment_id": 11,
                    "root_comment_id": 0,
                    "comment_type": "topic",
                    "content": "第一条评论",
                    "publish_time": "2026-11-30 09:46:51",
                    "author": {"uid": 7, "nickname": "读者甲", "avatar": "https://img.example.test/a.png"},
                    "stats": {"like_count": 2},
                    "interaction_state": {"liked": 0},
                    "reply_count": 0,
                    "reply_preview": []
                  }
                ],
                "page_info": {"cur": 2, "size": 20, "count": 40, "has_next": 1},
                "root_comment": [],
                "rating_state": {"has_rated": false, "rating_stars": 0, "comment_id": 0}
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.bookComments(
            query: CommentQuery(scope: .book, bookID: 1338, page: 2, pageSize: 20, sort: .latest)
        )

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.host, "comment.example.test")
        XCTAssertEqual(requests.first?.path, "/pc-comment-proxy/api/new-content-read/get-book-comments")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["volume_id"] as? Int, 0)
        XCTAssertEqual(body["chapter_id"] as? Int, 0)
        XCTAssertEqual(body["view"] as? String, "")
        XCTAssertEqual(body["comment_id"] as? Int, 0)
        XCTAssertEqual(body["page"] as? Int, 2)
        XCTAssertEqual(body["pageSize"] as? Int, 20)
        XCTAssertEqual(body["comment_sort"] as? String, "latest")
        XCTAssertEqual(body["rating_filter"] as? String, "all")
        XCTAssertEqual(body["include_user_interactions"] as? Int, 1)
        XCTAssertNil(body["security_key"])

        XCTAssertEqual(page.items.map(\.id), [11])
        XCTAssertEqual(page.items.first?.content, "第一条评论")
        XCTAssertEqual(page.page, 2)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.total, 40)
    }

    func testBookCommentsScopeMapsVolumeAndRatingViews() async throws {
        var bodies: [[String: Any]] = []
        MockURLProtocol.handler = { request in
            bodies.append(try Self.bodyJSON(request))
            return Self.response(json: """
            {"code": 0, "data": {"list": [], "page_info": {"cur": 1, "size": 20, "count": 0, "has_next": 0}}}
            """)
        }
        let client = makeClient()

        _ = try await client.bookComments(
            query: CommentQuery(scope: .volume(volumeID: 9), bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        )
        _ = try await client.bookComments(
            query: CommentQuery(scope: .rating, bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        )

        XCTAssertEqual(bodies[0]["volume_id"] as? Int, 9)
        XCTAssertEqual(bodies[0]["chapter_id"] as? Int, 0)
        XCTAssertEqual(bodies[0]["view"] as? String, "")
        XCTAssertEqual(bodies[1]["volume_id"] as? Int, 0)
        XCTAssertEqual(bodies[1]["view"] as? String, "rating")
    }

    func testBookCommentsFallsBackToMainBFFOnceWhenProxyFails() async throws {
        var hosts: [String] = []
        MockURLProtocol.handler = { request in
            let host = request.url?.host ?? ""
            hosts.append(host)
            if host == "comment.example.test" {
                return Self.response(json: """
                {"code": 5001, "message": "代理暂时不可用"}
                """)
            }
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [{"comment_id": 21, "content": "回退成功", "author": {"uid": 1, "nickname": "甲"}}],
                "page_info": {"cur": 1, "size": 20, "count": 1, "has_next": 0}
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.bookComments(
            query: CommentQuery(scope: .book, bookID: 1, page: 1, pageSize: 20, sort: .hot)
        )

        XCTAssertEqual(hosts, ["comment.example.test", "main.example.test"])
        XCTAssertEqual(page.items.first?.id, 21)
        XCTAssertEqual(page.items.first?.content, "回退成功")
    }

    func testBookCommentsThrowsAfterProxyAndMainBothFail() async throws {
        var hosts: [String] = []
        MockURLProtocol.handler = { request in
            hosts.append(request.url?.host ?? "")
            return Self.response(json: """
            {"code": 5001, "message": "评论不存在"}
            """)
        }
        let client = makeClient()

        do {
            _ = try await client.bookComments(
                query: CommentQuery(scope: .book, bookID: 1, page: 1, pageSize: 20, sort: .hot)
            )
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .business(code: 5001, message: "评论不存在"))
        }

        XCTAssertEqual(hosts, ["comment.example.test", "main.example.test"])
    }

    func testBookCommentsMapsDualFieldNames() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "items": [
                  {
                    "commentId": 31,
                    "rootCommentId": 0,
                    "commentType": "rating",
                    "content": "写得很棒",
                    "publishTime": "2026-11-30 09:46:51",
                    "author": {
                      "uid": 8,
                      "nickname": "读者乙",
                      "avatar": "https://img.example.test/b.png",
                      "level": {"name": "平民", "level": 1},
                      "followed": 1,
                      "can_dm": 1,
                      "dm_disabled_reason": ""
                    },
                    "likeCount": 7,
                    "liked": 1,
                    "replyCount": 2,
                    "replies": [
                      {"commentId": 32, "rootCommentId": 31, "content": "回复一", "author": {"uid": 9, "nickname": "读者丙"}}
                    ],
                    "isMine": 1,
                    "imageUrls": ["https://img.example.test/comment.jpg"],
                    "ratingStars": 4,
                    "reply_to": {"comment_id": 99, "uid": 5, "nickname": "被回复者"}
                  }
                ],
                "pagination": {"page": 1, "page_size": 20, "total": 40, "page_count": 2},
                "rating_summary": {
                  "average_rating": 4.5,
                  "rating_count": 20,
                  "rating_displayable": 1,
                  "rating_status": "visible"
                },
                "rating_state": {"has_rated": 1, "rating_stars": 4, "comment_id": 555}
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.bookComments(
            query: CommentQuery(scope: .rating, bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        )

        let comment = try XCTUnwrap(page.items.first)
        XCTAssertEqual(comment.id, 31)
        XCTAssertEqual(comment.rootCommentID, 0)
        XCTAssertEqual(comment.replyToCommentID, 99)
        XCTAssertEqual(comment.replyToNickname, "被回复者")
        XCTAssertEqual(comment.author.uid, 8)
        XCTAssertEqual(comment.author.nickname, "读者乙")
        XCTAssertEqual(comment.author.avatarURL, URL(string: "https://img.example.test/b.png"))
        XCTAssertEqual(comment.author.levelName, "平民")
        XCTAssertEqual(comment.author.level, 1)
        XCTAssertTrue(comment.author.followed)
        XCTAssertTrue(comment.author.canDM)
        XCTAssertEqual(comment.content, "写得很棒")
        XCTAssertEqual(comment.media.map(\.url.absoluteString), ["https://img.example.test/comment.jpg"])
        XCTAssertNotNil(comment.publishedAt)
        XCTAssertEqual(comment.likeCount, 7)
        XCTAssertTrue(comment.liked)
        XCTAssertEqual(comment.replyCount, 2)
        XCTAssertEqual(comment.replies.map(\.id), [32])
        XCTAssertTrue(comment.isMine)
        XCTAssertEqual(comment.ratingStars, 4)
        XCTAssertEqual(comment.commentType, .rating)

        let summary = try XCTUnwrap(page.ratingSummary)
        XCTAssertEqual(summary.average, 4.5)
        XCTAssertEqual(summary.count, 20)
        XCTAssertTrue(summary.displayable)
        XCTAssertEqual(summary.status, "visible")
        XCTAssertTrue(summary.hasRated)
        XCTAssertEqual(summary.myStars, 4)
        XCTAssertEqual(summary.myCommentID, 555)
        XCTAssertEqual(page.page, 1)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.total, 40)
    }

    func testBookCommentsMapsSnakeCaseStatsInteractionPreviewAndPageInfo() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "comment_id": 41,
                    "root_comment_id": 0,
                    "comment_type": "topic",
                    "content": "旧写法",
                    "publish_time": "2026-11-30 09:46:51",
                    "author": {"uid": 10, "nickname": "读者丁", "level": {"name": "见习", "level": 2}, "medals": ["徽章"]},
                    "stats": {"like_count": 3, "conversation_count": 1},
                    "interaction_state": {"liked": 1},
                    "reply_count": 3,
                    "reply_preview": [
                      {"comment_id": 42, "root_comment_id": 41, "content": "预览一", "author": {"uid": 11, "nickname": "甲"}},
                      {"comment_id": 43, "root_comment_id": 41, "content": "预览二", "author": {"uid": 12, "nickname": "乙"}}
                    ],
                    "reply_to": [],
                    "rating": {"rating_stars": 5},
                    "imageUrls": []
                  }
                ],
                "page_info": {"cur": 2, "size": 10, "count": 25, "has_next": 1},
                "root_comment": []
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.bookComments(
            query: CommentQuery(scope: .book, bookID: 1338, page: 2, pageSize: 10, sort: .hot)
        )

        let comment = try XCTUnwrap(page.items.first)
        XCTAssertEqual(comment.likeCount, 3)
        XCTAssertTrue(comment.liked)
        XCTAssertEqual(comment.replyCount, 3)
        XCTAssertEqual(comment.replies.map(\.id), [42, 43])
        XCTAssertEqual(comment.author.medals, ["徽章"])
        XCTAssertEqual(comment.ratingStars, 5)
        XCTAssertNil(comment.replyToCommentID)
        XCTAssertEqual(comment.commentType, .topic)
        XCTAssertEqual(page.page, 2)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.total, 25)
    }

    func testBookCommentsMapsCombinedSnakeAndCamelKeys() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "comment_id": 51,
                    "commentId": 51,
                    "root_comment_id": 0,
                    "rootCommentId": 0,
                    "comment_type": "topic",
                    "content": "双写",
                    "publish_time": "2026-11-30 09:46:51",
                    "publishTime": "2026-11-30 09:46:51",
                    "author": {"uid": 13, "nickname": "读者戊", "avatar": "https://img.example.test/e.png", "level": {"name": "平民", "level": 1}},
                    "stats": {"like_count": 4},
                    "likeCount": 4,
                    "interaction_state": {"liked": 1},
                    "liked": 1,
                    "reply_count": 1,
                    "replyCount": 1,
                    "reply_preview": [],
                    "replies": [],
                    "isMine": 0,
                    "imageUrls": [],
                    "ratingStars": 0
                  }
                ],
                "page_info": {"cur": 1, "size": 20, "count": 1, "has_next": 0}
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.bookComments(
            query: CommentQuery(scope: .book, bookID: 1, page: 1, pageSize: 20, sort: .hot)
        )

        let comment = try XCTUnwrap(page.items.first)
        XCTAssertEqual(comment.id, 51)
        XCTAssertEqual(comment.content, "双写")
        XCTAssertEqual(comment.author.nickname, "读者戊")
        XCTAssertEqual(comment.likeCount, 4)
        XCTAssertTrue(comment.liked)
        XCTAssertEqual(comment.replyCount, 1)
        XCTAssertNotNil(comment.publishedAt)
        XCTAssertFalse(page.hasMore)
    }

    func testBookCommentsMapsEmptyInsufficientRatingSummary() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [],
                "page_info": {"cur": 1, "size": 20, "count": 0, "has_next": 0},
                "rating_summary": {
                  "average_rating": 0,
                  "rating_count": 0,
                  "rating_displayable": 0,
                  "rating_status": "insufficient_rating_count"
                }
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.bookComments(
            query: CommentQuery(scope: .rating, bookID: 1, page: 1, pageSize: 20, sort: .hot)
        )

        XCTAssertTrue(page.items.isEmpty)
        XCTAssertFalse(page.hasMore)
        let summary = try XCTUnwrap(page.ratingSummary)
        XCTAssertFalse(summary.displayable)
        XCTAssertEqual(summary.count, 0)
        XCTAssertEqual(summary.status, "insufficient_rating_count")
    }

    func testCommentEmojiListMapsImageCodesOnly() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "id": 10,
                    "name": "幸运星",
                    "type": 3,
                    "items": [
                      {"id": 815, "code": "[s:1]", "url": "https://static.example.test/ls1.gif", "width": 60, "height": 67},
                      {"id": 936, "code": "😀", "url": "😀"}
                    ]
                  },
                  {
                    "id": 15,
                    "name": "猫猫",
                    "type": 3,
                    "items": [
                      {"id": 1048, "code": "{:neko46:}", "url": "https://static.example.test/46.gif"}
                    ]
                  }
                ]
              }
            }
            """)
        }
        let client = makeClient()

        let emojis = try await client.commentEmojiList()

        XCTAssertEqual(requests.first?.host, "main.example.test")
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/comment-emoji-list-v1")
        XCTAssertNil(requests.first?.body["security_key"])
        XCTAssertEqual(emojis.map(\.code), ["[s:1]", "{:neko46:}"])
        XCTAssertEqual(emojis.first?.url.absoluteString, "https://static.example.test/ls1.gif")
        XCTAssertEqual(emojis.first?.width, 60)
        XCTAssertEqual(emojis.first?.height, 67)
        XCTAssertEqual(emojis.last?.id, 1048)
    }

    func testBookDetailMapsRatingSummaryFields() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "book_id": 1338,
                "title": "测试书",
                "rating_score": 0.9933,
                "rating_score_10": 9.9,
                "rating_stars_average": 4.97,
                "rating_count": 90,
                "rating_displayable": 1,
                "rating_status": "visible",
                "rating_min_count": 30
              }
            }
            """)
        }
        let book = try await makeClient().bookDetail(bookID: 1338)

        XCTAssertEqual(book.ratingScore, 0.9933)
        XCTAssertEqual(book.ratingStarsAverage, 4.97)
        XCTAssertEqual(book.ratingCount, 90)
        XCTAssertEqual(book.ratingDisplayable, true)
        XCTAssertEqual(book.ratingStatus, "visible")
        XCTAssertEqual(book.ratingMinCount, 30)
        XCTAssertTrue(book.hasDisplayableRating)
        XCTAssertTrue(book.ratingSummary.displayable)
        XCTAssertEqual(book.ratingSummary.average, 4.97)
        XCTAssertEqual(book.ratingSummary.count, 90)
    }

    func testBookDetailHidesRatingWhenNotDisplayableOrInsufficient() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "book_id": 33298,
                "title": "人数不足",
                "rating_score": 0.2,
                "rating_stars_average": 4.9,
                "rating_count": 2,
                "rating_displayable": 0,
                "rating_status": "insufficient_rating_count",
                "rating_min_count": 30
              }
            }
            """)
        }
        let book = try await makeClient().bookDetail(bookID: 33298)

        XCTAssertFalse(book.hasDisplayableRating)
        XCTAssertFalse(book.ratingSummary.displayable)
    }

    private func makeClient() -> BFFAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return BFFAPIClient(
            baseURL: URL(string: "https://main.example.test/api/pc-proxy")!,
            commentBaseURL: URL(string: "https://comment.example.test/pc-comment-proxy")!,
            session: URLSession(configuration: configuration)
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
