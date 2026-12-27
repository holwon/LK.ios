import XCTest
@testable import LKS

final class DynamicAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testDynamicFeedSendsMixedTabAndMapsSnakeCaseFields() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "dynamic_id": 901,
                    "author": {
                      "uid": 77,
                      "nickname": "星野",
                      "avatar": "https://img.example.test/a.png",
                      "level": {"name": "平民", "level": 2},
                      "medals": ["资深"]
                    },
                    "target_type": "short_post",
                    "event_type": "short_post_published",
                    "title": "新动态标题",
                    "summary": "摘要",
                    "content": "完整正文",
                    "media": [
                      "https://img.example.test/1.jpg",
                      {"url": "https://img.example.test/2.jpg", "width": 800, "height": 600}
                    ],
                    "topic_tags": ["轻小说", {"id": 5, "name": "推荐"}],
                    "stats": {"like_count": 12, "comment_count": 3, "favorite_count": 4},
                    "interaction_state": {"liked": 1, "favorited": 0, "read": 1},
                    "feed_time": "2026-12-27 10:00:00",
                    "target_brief": {
                      "book_id": 1338,
                      "title": "测试书",
                      "cover_url": "https://img.example.test/c.png"
                    }
                  }
                ],
                "page_info": {"cur": 1, "size": 20, "count": 1, "has_next": 0},
                "next_cursor": ""
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.dynamicFeed(tab: .mixed, cursor: nil, page: 1, pageSize: 20)

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/dynamic/get-feed-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["tab"] as? String, "mixed")
        XCTAssertEqual(body["cursor"] as? String, "")
        XCTAssertEqual(body["page"] as? Int, 1)
        XCTAssertEqual(body["page_size"] as? Int, 20)
        XCTAssertEqual(body["pageSize"] as? Int, 20)
        XCTAssertNil(body["security_key"])

        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.id, 901)
        XCTAssertEqual(item.author.uid, 77)
        XCTAssertEqual(item.author.nickname, "星野")
        XCTAssertEqual(item.author.avatarURL, URL(string: "https://img.example.test/a.png"))
        XCTAssertEqual(item.author.levelName, "平民")
        XCTAssertEqual(item.author.level, 2)
        XCTAssertEqual(item.author.medals, ["资深"])
        XCTAssertEqual(item.eventType, "short_post_published")
        XCTAssertEqual(item.title, "新动态标题")
        XCTAssertEqual(item.summary, "摘要")
        XCTAssertEqual(item.content, "完整正文")
        XCTAssertEqual(
            item.media.map(\.url.absoluteString),
            ["https://img.example.test/1.jpg", "https://img.example.test/2.jpg"]
        )
        XCTAssertEqual(item.media.last?.width, 800)
        XCTAssertEqual(item.media.last?.height, 600)
        XCTAssertEqual(item.topics.map(\.name), ["轻小说", "推荐"])
        XCTAssertEqual(item.topics.last?.id, "5")
        XCTAssertEqual(item.likeCount, 12)
        XCTAssertEqual(item.commentCount, 3)
        XCTAssertEqual(item.favoriteCount, 4)
        XCTAssertTrue(item.liked)
        XCTAssertFalse(item.favorited)
        XCTAssertTrue(item.read)
        XCTAssertNotNil(item.time)
        XCTAssertEqual(item.feedTimeText, "2026-12-27 10:00:00")
        XCTAssertEqual(
            item.bookReference,
            DynamicBookReference(
                bookID: 1338,
                title: "测试书",
                coverURL: URL(string: "https://img.example.test/c.png")
            )
        )
        XCTAssertEqual(page.page, 1)
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
        XCTAssertEqual(page.total, 1)
    }

    func testShortPostTargetBriefDoesNotBecomeBookReference() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "dynamic_id": 902,
                    "author": {"uid": 77, "nickname": "星野"},
                    "event_type": "short_post_published",
                    "summary": "短动态正文",
                    "target_brief": {
                      "target_type": "short_post",
                      "target_id": 396,
                      "title": "短动态标题",
                      "cover_url": "https://img.example.test/cover.jpg"
                    }
                  }
                ],
                "has_more": 0
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.dynamicFeed(tab: .mixed, cursor: nil, page: 1, pageSize: 20)

        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.content, "短动态正文")
        XCTAssertNil(item.bookReference)
    }

    func testVolumeTargetBriefUsesExplicitBookID() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "dynamic_id": 903,
                    "author": {"uid": 77, "nickname": "星野"},
                    "event_type": "volume_created",
                    "target_brief": {
                      "target_type": "volume",
                      "target_id": 51654,
                      "book_id": 1055,
                      "title": "第三卷",
                      "cover_url": "https://img.example.test/cover.jpg"
                    }
                  }
                ],
                "has_more": 0
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.dynamicFeed(tab: .mixed, cursor: nil, page: 1, pageSize: 20)

        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.bookReference?.bookID, 1055)
        XCTAssertEqual(item.bookReference?.title, "第三卷")
    }

    func testDynamicFeedFollowUsesCursorSecurityKeyAndMapsAliases() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "items": [
                  {
                    "dynamicId": 902,
                    "author": {"uid": 9, "nickname": "作者"},
                    "event_type": "short_post",
                    "summary": "仅摘要",
                    "media": "[\\"https://img.example.test/x.jpg\\"]",
                    "topicTags": [{"topic_tag_id": 7, "name": "话题"}],
                    "stats": {"like_count": "5", "comment_count": 1, "favorite_count": 2},
                    "interaction_state": {"liked": 0, "favorited": 1, "read": 0},
                    "feed_time": 1766800000,
                    "target_brief": {
                      "bookId": 12,
                      "book_title": "关联书",
                      "cover": "https://img.example.test/b.png"
                    }
                  }
                ],
                "page": 2,
                "page_size": 10,
                "has_more": 1,
                "next_cursor": "cursor-2"
              }
            }
            """)
        }
        let client = makeClient(securityKey: "guestless-key")

        let page = try await client.dynamicFeed(tab: .follow, cursor: "cur-1", page: 2, pageSize: 10)

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/dynamic/get-feed-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["tab"] as? String, "follow")
        XCTAssertEqual(body["cursor"] as? String, "cur-1")
        XCTAssertEqual(body["page"] as? Int, 2)
        XCTAssertEqual(body["page_size"] as? Int, 10)
        XCTAssertEqual(body["pageSize"] as? Int, 10)
        XCTAssertEqual(body["security_key"] as? String, "guestless-key")

        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.id, 902)
        XCTAssertEqual(item.content, "仅摘要")
        XCTAssertEqual(item.media.map(\.url.absoluteString), ["https://img.example.test/x.jpg"])
        XCTAssertEqual(item.topics.map(\.name), ["话题"])
        XCTAssertEqual(item.topics.first?.id, "7")
        XCTAssertEqual(item.likeCount, 5)
        XCTAssertEqual(item.commentCount, 1)
        XCTAssertEqual(item.favoriteCount, 2)
        XCTAssertFalse(item.liked)
        XCTAssertTrue(item.favorited)
        XCTAssertFalse(item.read)
        XCTAssertNotNil(item.time)
        XCTAssertEqual(item.bookReference?.bookID, 12)
        XCTAssertEqual(item.bookReference?.title, "关联书")
        XCTAssertEqual(item.bookReference?.coverURL, URL(string: "https://img.example.test/b.png"))
        XCTAssertEqual(page.page, 2)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextCursor, "cursor-2")
    }

    func testDynamicDetailUnwrapsEnvelopeAndDirectPayload() async throws {
        var requests: [CapturedRequest] = []
        var responseIndex = 0
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            responseIndex += 1
            if responseIndex == 1 {
                return Self.response(json: """
                {
                  "code": 0,
                  "data": {
                    "dynamic": {
                      "dynamic_id": 501,
                      "author": {"uid": 3, "nickname": "详情作者"},
                      "content": "详情正文",
                      "like_count": 9,
                      "comment_count": 4,
                      "favorite_count": 2
                    }
                  }
                }
                """)
            }
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "dynamic_id": 502,
                "author": {"uid": 4, "nickname": "直接作者"},
                "content": "直接返回正文",
                "target_detail": {
                  "book": {
                    "book_id": 42,
                    "book_title": "详情关联书",
                    "cover_url": "https://img.example.test/d.png"
                  }
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "detail-key")

        let first = try await client.dynamicDetail(dynamicID: 501)
        let second = try await client.dynamicDetail(dynamicID: 502)

        XCTAssertEqual(requests.map(\.path), [
            "/api/pc-proxy/api/dynamic/get-detail-v1",
            "/api/pc-proxy/api/dynamic/get-detail-v1"
        ])
        XCTAssertEqual(requests[0].body["dynamic_id"] as? Int, 501)
        XCTAssertEqual(requests[0].body["security_key"] as? String, "detail-key")
        XCTAssertEqual(requests[1].body["dynamic_id"] as? Int, 502)

        XCTAssertEqual(first.id, 501)
        XCTAssertEqual(first.content, "详情正文")
        XCTAssertEqual(first.likeCount, 9)
        XCTAssertEqual(first.commentCount, 4)
        XCTAssertEqual(first.favoriteCount, 2)
        XCTAssertEqual(second.id, 502)
        XCTAssertEqual(second.content, "直接返回正文")
        XCTAssertEqual(
            second.bookReference,
            DynamicBookReference(
                bookID: 42,
                title: "详情关联书",
                coverURL: URL(string: "https://img.example.test/d.png")
            )
        )
    }

    func testDynamicUnreadMapsAliasesAndGuestSkipsNetwork() async throws {
        var requestCount = 0
        MockURLProtocol.handler = { _ in
            requestCount += 1
            return Self.response(json: """
            {"code": 0, "data": {"all_unread": 5, "follow_unread": 2, "news_unread": 1, "storage_ready": 1}}
            """)
        }
        let guest = makeClient()
        let guestUnread = try await guest.dynamicUnread()
        XCTAssertEqual(guestUnread, .zero)
        XCTAssertEqual(requestCount, 0)

        let client = makeClient(securityKey: "unread-key")
        let unread = try await client.dynamicUnread()
        XCTAssertEqual(requestCount, 1)
        XCTAssertEqual(unread.allUnread, 5)
        XCTAssertEqual(unread.followUnread, 2)
        XCTAssertEqual(unread.newsUnread, 1)
        XCTAssertTrue(unread.storageReady)
        XCTAssertTrue(unread.hasUnread)

        var secondRequestCount = 0
        MockURLProtocol.handler = { request in
            secondRequestCount += 1
            XCTAssertEqual(try Self.bodyJSON(request)["security_key"] as? String, "unread-key")
            return Self.response(json: """
            {"code": 0, "data": {"allUnread": "3", "followUnread": 0, "newsUnread": 0, "storageReady": true}}
            """)
        }
        let aliased = try await client.dynamicUnread()
        XCTAssertEqual(secondRequestCount, 1)
        XCTAssertEqual(aliased.allUnread, 3)
        XCTAssertFalse(aliased.storageReady == false)
    }

    func testMarkDynamicReadSendsParametersAndGuestSkipsNetwork() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: "{\"code\": 0, \"data\": {}}")
        }
        let guest = makeClient()
        try await guest.markDynamicRead(
            tab: .mixed,
            lastReadDynamicID: 901,
            lastReadFeedTime: "2026-12-27 10:00:00"
        )
        XCTAssertTrue(requests.isEmpty)

        let client = makeClient(securityKey: "read-key")
        try await client.markDynamicRead(
            tab: .follow,
            lastReadDynamicID: 902,
            lastReadFeedTime: "2026-12-27 11:00:00"
        )
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/dynamic/mark-read-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["tab"] as? String, "follow")
        XCTAssertEqual(body["last_read_dynamic_id"] as? Int, 902)
        XCTAssertEqual(body["last_read_feed_time"] as? String, "2026-12-27 11:00:00")
        XCTAssertEqual(body["security_key"] as? String, "read-key")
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
