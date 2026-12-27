import XCTest
@testable import LKS

final class MessageAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testUnreadSummarySendsSecurityKeyAndMapsSummary() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "unread_count": 12,
                "reply_count": 3,
                "mention_count": 2,
                "like_count": 4,
                "fan_count": 1,
                "system_count": 2,
                "dm_count": 5
              }
            }
            """)
        }
        let client = makeClient(securityKey: "summary-key")

        let summary = try await client.messageUnreadSummary()

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/message-unread-v1")
        XCTAssertEqual(requests.first?.body["security_key"] as? String, "summary-key")
        XCTAssertEqual(
            summary,
            MessageSummary(
                unreadCount: 12,
                replyCount: 3,
                mentionCount: 2,
                likeCount: 4,
                fanCount: 1,
                systemCount: 2,
                dmCount: 5
            )
        )
        XCTAssertEqual(summary.categoryUnreadTotal, 17)
        XCTAssertEqual(summary.totalUnread, 17)
        XCTAssertTrue(summary.hasUnread)
    }

    func testUnreadSummarySupportsAlternateKeys() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "total_unread": 6,
                "replies": 1,
                "mentions": 2,
                "likes": 3,
                "fans": 4,
                "notifications": 5,
                "dm_unread": 6
              }
            }
            """)
        }
        let client = makeClient(securityKey: "summary-key")

        let summary = try await client.messageUnreadSummary()

        XCTAssertEqual(summary.unreadCount, 6)
        XCTAssertEqual(summary.replyCount, 1)
        XCTAssertEqual(summary.mentionCount, 2)
        XCTAssertEqual(summary.likeCount, 3)
        XCTAssertEqual(summary.fanCount, 4)
        XCTAssertEqual(summary.systemCount, 5)
        XCTAssertEqual(summary.dmCount, 6)
    }

    func testMessageListConvertsUIPageToZeroBasedPageAndMapsItems() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "message_id": 901,
                    "user": {
                      "uid": 7,
                      "nickname": "星野",
                      "avatar": "https://img.example.test/a.png",
                      "level": {"name": "平民", "level": 2}
                    },
                    "source_name": "星野",
                    "title": "回复了你的评论",
                    "content": "<b>谢谢分享</b>",
                    "quote_text": "原评论内容",
                    "category_text": "回复我的",
                    "target_type": "book_comment",
                    "target_book_id": "1338",
                    "target_comment_id": "77",
                    "target_reply_id": "88",
                    "root_comment_id": "77",
                    "created_at": "2026-12-27 10:00:00",
                    "unread": 1
                  },
                  {
                    "id": 902,
                    "sender": {"uid": 8, "nickname": "读者8"},
                    "source_name": "读者8",
                    "message": "收到一个赞",
                    "target_url": "https://www.lightnovel.fun/cn/user/8",
                    "time": 1766800000,
                    "unread": 0
                  }
                ],
                "page_info": {"cur": 1, "size": 2, "count": 5, "has_next": 1}
              }
            }
            """)
        }
        let client = makeClient(securityKey: "list-key")

        let page = try await client.messageList(category: .reply, page: 2, pageSize: 20)

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/message-replies-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["security_key"] as? String, "list-key")
        XCTAssertEqual(body["page"] as? Int, 1)
        XCTAssertEqual(body["page_size"] as? Int, 20)
        XCTAssertNil(body["filter"])

        XCTAssertEqual(page.page, 2)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.total, 5)
        XCTAssertEqual(page.items.map(\.id), [901, 902])

        let first = try XCTUnwrap(page.items.first)
        XCTAssertEqual(first.category, .reply)
        XCTAssertEqual(first.title, "回复了你的评论")
        XCTAssertEqual(first.content, "谢谢分享")
        XCTAssertEqual(first.quoteText, "原评论内容")
        XCTAssertEqual(first.sourceUser?.uid, 7)
        XCTAssertEqual(first.sourceUser?.nickname, "星野")
        XCTAssertEqual(first.avatarURL, URL(string: "https://img.example.test/a.png"))
        XCTAssertEqual(first.time, FlexibleDate.date(fromString: "2026-12-27 10:00:00"))
        XCTAssertTrue(first.unread)
        XCTAssertEqual(first.target, .bookComment(bookID: 1338, volumeID: 0, commentID: 77))
        XCTAssertEqual(first.rawReplyID, 88)
        XCTAssertEqual(first.rawRootCommentID, 77)
        XCTAssertEqual(first.sourceCommentID, 88)
        XCTAssertEqual(first.resolvedRootCommentID, 77)
        XCTAssertEqual(first.replyToCommentID, 88)

        let second = try XCTUnwrap(page.items.last)
        XCTAssertEqual(second.target, .user(uid: 8))
        XCTAssertEqual(second.sourceName, "读者8")
        XCTAssertFalse(second.unread)
        XCTAssertNotNil(second.time)
    }

    func testMessageListUsesMentionFilterAndCategoryEndpoints() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {"code": 0, "data": {"items": [], "pagination": {"page": 0, "page_size": 10, "total": 0, "page_count": 0}}}
            """)
        }
        let client = makeClient(securityKey: "list-key")

        _ = try await client.messageList(category: .mention, page: 1, pageSize: 10)
        _ = try await client.messageList(category: .like, page: 3, pageSize: 10)
        _ = try await client.messageList(category: .fan, page: 1, pageSize: 10)
        _ = try await client.messageList(category: .system, page: 1, pageSize: 10)

        XCTAssertEqual(requests.map(\.path), [
            "/api/pc-proxy/api/bff/message-replies-v1",
            "/api/pc-proxy/api/bff/message-likes-v1",
            "/api/pc-proxy/api/bff/message-fans-v1",
            "/api/pc-proxy/api/bff/message-system-v1"
        ])
        XCTAssertEqual(requests[0].body["filter"] as? String, "mention")
        XCTAssertEqual(requests[0].body["page"] as? Int, 0)
        XCTAssertEqual(requests[1].body["page"] as? Int, 2)
        XCTAssertNil(requests[1].body["filter"])
        XCTAssertNil(requests[2].body["filter"])
        XCTAssertNil(requests[3].body["filter"])
    }

    func testMarkMessagesReadSendsScopeCategoryTimestampAndNonce() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: "{\"code\": 0, \"data\": {}}")
        }
        let client = makeClient(securityKey: "read-key")
        let before = Int(Date().timeIntervalSince1970)

        try await client.markMessagesRead(scope: .category(.like))
        try await client.markMessagesRead(scope: .all)

        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/bff/message-mark-read-v1")
        let categoryBody = requests[0].body
        XCTAssertEqual(categoryBody["security_key"] as? String, "read-key")
        XCTAssertEqual(categoryBody["scope"] as? String, "category")
        XCTAssertEqual(categoryBody["category"] as? String, "like")
        let ts = try XCTUnwrap(categoryBody["ts"] as? Int)
        XCTAssertGreaterThanOrEqual(ts, before)
        let nonce = try XCTUnwrap(categoryBody["nonce"] as? String)
        XCTAssertFalse(nonce.isEmpty)
        XCTAssertTrue(nonce.allSatisfy { $0.isLetter || $0.isNumber })

        let allBody = requests[1].body
        XCTAssertEqual(allBody["scope"] as? String, "all")
        XCTAssertNil(allBody["category"])
        XCTAssertNotNil(allBody["ts"])
        XCTAssertNotNil(allBody["nonce"])
    }

    func testMessageTextSanitizerStripsHTMLAndDecodesEntities() {
        XCTAssertEqual(
            MessageTextSanitizer.plainText("  <b>你好</b> &amp; <i>世界</i> &lt;3  "),
            "你好 & 世界 <3"
        )
    }

    func testGuestMessageRequestsShortCircuitWithoutNetwork() async throws {
        var requestCount = 0
        MockURLProtocol.handler = { _ in
            requestCount += 1
            return Self.response(json: "{\"code\": 0, \"data\": {}}")
        }
        let client = makeClient()

        let summary = try await client.messageUnreadSummary()
        let page = try await client.messageList(category: .reply, page: 1, pageSize: 20)
        try await client.markMessagesRead(scope: .all)

        XCTAssertEqual(summary, .zero)
        XCTAssertTrue(page.items.isEmpty)
        XCTAssertFalse(page.hasMore)
        XCTAssertEqual(requestCount, 0)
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
