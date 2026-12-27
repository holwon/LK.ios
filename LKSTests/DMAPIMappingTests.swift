import XCTest
@testable import LKS

final class DMAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testDMConversationsSendsZeroBasedPageAndMapsTolerantConversations() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "conversation_id": 501,
                    "peer_uid": "77",
                    "peer": {
                      "uid": 77,
                      "nickname": "星野",
                      "avatar": "https://img.example.test/a.png",
                      "level": {"name": "骑士", "level": 5}
                    },
                    "conversation_type": "dm",
                    "can_send": 1,
                    "deny_reason_code": "",
                    "last_message": "<b>你好</b>",
                    "unread_count": "3",
                    "updated_at": "2026-12-27 10:00:00"
                  },
                  {
                    "thread_id": "502",
                    "user_info": {
                      "uid": 88,
                      "nickname": "夜航"
                    },
                    "summary": "在吗",
                    "deny_reason_code": "dm_blocked",
                    "unread": 0,
                    "time": 1766800000
                  }
                ],
                "page_info": {"page": 0, "page_size": 20, "total": 42, "has_next": 1}
              }
            }
            """)
        }
        let client = makeClient(securityKey: "dm-key")

        let page = try await client.dmConversations(page: 1, pageSize: 20)
        _ = try await client.dmConversations(page: 2, pageSize: 20)

        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/bff/dm-conversations-v1")
        XCTAssertEqual(requests[0].body["security_key"] as? String, "dm-key")
        XCTAssertEqual(requests[0].body["page"] as? Int, 0)
        XCTAssertEqual(requests[0].body["page_size"] as? Int, 20)
        XCTAssertEqual(requests[1].body["page"] as? Int, 1)
        XCTAssertEqual(requests[1].body["page_size"] as? Int, 20)

        XCTAssertEqual(page.items.count, 2)
        XCTAssertEqual(page.page, 1)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.total, 42)

        let first = page.items[0]
        XCTAssertEqual(first.id, 501)
        XCTAssertEqual(first.conversationID, 501)
        XCTAssertEqual(first.peerUID, 77)
        XCTAssertEqual(first.displayName, "星野")
        XCTAssertEqual(first.avatarURL, URL(string: "https://img.example.test/a.png"))
        XCTAssertEqual(first.peer.levelText, "骑士")
        XCTAssertEqual(first.lastMessage, "你好")
        XCTAssertEqual(first.unreadCount, 3)
        XCTAssertNotNil(first.time)
        XCTAssertTrue(first.canSend)
        XCTAssertNil(first.denyReasonCode)

        let second = page.items[1]
        XCTAssertEqual(second.id, 502)
        XCTAssertEqual(second.peerUID, 88)
        XCTAssertEqual(second.displayName, "夜航")
        XCTAssertEqual(second.lastMessage, "在吗")
        XCTAssertEqual(second.unreadCount, 0)
        XCTAssertNotNil(second.time)
        XCTAssertFalse(second.canSend)
        XCTAssertEqual(second.denyReasonCode, "dm_blocked")
    }

    func testDMConversationsAcceptsTopLevelArrayAndInfersHasMore() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": [
                {
                  "id": 601,
                  "peer_uid": 61,
                  "user": {"uid": 61, "nickname": "读者61"},
                  "last_message_text": "最近一条",
                  "updatedAt": 1766800000,
                  "canSend": true
                }
              ]
            }
            """)
        }
        let client = makeClient(securityKey: "dm-key")

        let page = try await client.dmConversations(page: 1, pageSize: 20)

        XCTAssertEqual(page.items.map(\.id), [601])
        XCTAssertEqual(page.items.first?.peerUID, 61)
        XCTAssertEqual(page.items.first?.displayName, "读者61")
        XCTAssertEqual(page.items.first?.lastMessage, "最近一条")
        XCTAssertFalse(page.hasMore)

        let fullPage = try? await {
            MockURLProtocol.handler = { _ in
                Self.response(json: """
                {"code": 0, "data": [{"id": 601, "peer_uid": 61, "user": {"uid": 61}, "last_message": "a"}]}
                """)
            }
            return try await makeClient(securityKey: "dm-key").dmConversations(page: 1, pageSize: 1)
        }()
        XCTAssertEqual(fullPage?.hasMore, true)
    }

    func testDMMessagesSendsPeerAndZeroBasedPageAndOrdersChronologically() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "items": [
                  {
                    "message_id": 12,
                    "conversation_id": "501",
                    "sender": {"uid": 7, "nickname": "我"},
                    "content_text": "<i>第二条</i>",
                    "created_at": "2026-12-27 10:02:00",
                    "mine": true,
                    "message_type": "text"
                  },
                  {
                    "id": 11,
                    "conversation_id": 501,
                    "user": {"uid": 77, "nickname": "星野"},
                    "content": "第一条",
                    "time": "2026-12-27 10:01:00",
                    "is_mine": 0
                  },
                  {
                    "message_id": 10,
                    "peer": {"uid": 77},
                    "body": "更早一条",
                    "sent_at": 1766800000,
                    "from_me": "false"
                  }
                ],
                "pagination": {"page": 0, "page_size": 20, "total": 3, "has_more": 0}
              }
            }
            """)
        }
        let client = makeClient(securityKey: "dm-key")

        let page = try await client.dmMessages(peerUID: 77, page: 1, pageSize: 20)
        _ = try await client.dmMessages(peerUID: 77, page: 2, pageSize: 20)

        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/bff/dm-messages-v1")
        XCTAssertEqual(requests[0].body["security_key"] as? String, "dm-key")
        XCTAssertEqual(requests[0].body["peer_uid"] as? Int, 77)
        XCTAssertEqual(requests[0].body["page"] as? Int, 0)
        XCTAssertEqual(requests[0].body["page_size"] as? Int, 20)
        XCTAssertEqual(requests[1].body["page"] as? Int, 1)

        XCTAssertEqual(page.page, 1)
        XCTAssertFalse(page.hasMore)
        XCTAssertEqual(page.items.count, 3)
        XCTAssertLessThan(page.items[0].time!, page.items[1].time!)
        XCTAssertEqual(page.items.map(\.id), [10, 11, 12])

        let oldest = page.items[0]
        XCTAssertEqual(oldest.senderUID, 77)
        XCTAssertFalse(oldest.isMine)
        XCTAssertEqual(oldest.content, "更早一条")

        let peerMessage = page.items[1]
        XCTAssertEqual(peerMessage.senderUID, 77)
        XCTAssertEqual(peerMessage.content, "第一条")
        XCTAssertFalse(peerMessage.isMine)
        XCTAssertEqual(peerMessage.conversationID, 501)

        let mine = page.items[2]
        XCTAssertEqual(mine.senderUID, 7)
        XCTAssertEqual(mine.content, "第二条")
        XCTAssertTrue(mine.isMine)
        XCTAssertEqual(mine.messageType, "text")
        XCTAssertEqual(mine.conversationID, 501)
    }

    func testDMThreadStateSendsPeerAndZeroConversationAndMapsDeniedReason() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "can_dm": 0,
                "dm_disabled_reason": "对方已关闭私信",
                "dm_disabled_reason_code": "dm_closed",
                "conversation_id": "501"
              }
            }
            """)
        }
        let client = makeClient(securityKey: "dm-key")

        let state = try await client.dmThreadState(peerUID: 77)

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/bff/dm-thread-state-v1")
        XCTAssertEqual(requests[0].body["security_key"] as? String, "dm-key")
        XCTAssertEqual(requests[0].body["peer_uid"] as? Int, 77)
        XCTAssertEqual(requests[0].body["conversation_id"] as? Int, 0)

        XCTAssertFalse(state.canDM)
        XCTAssertEqual(state.disabledReason, "对方已关闭私信")
        XCTAssertEqual(state.disabledReasonCode, "dm_closed")
        XCTAssertEqual(state.conversationID, 501)
        XCTAssertEqual(state.resolvedDisabledReason, "对方已关闭私信")
    }

    func testDMThreadStateDefaultsReasonWhenDeniedWithoutText() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 0, "data": {"can_dm": false}}
            """)
        }
        let client = makeClient(securityKey: "dm-key")

        let state = try await client.dmThreadState(peerUID: 77)

        XCTAssertFalse(state.canDM)
        XCTAssertNil(state.disabledReason)
        XCTAssertNil(state.conversationID)
        XCTAssertEqual(state.resolvedDisabledReason, "对方暂时无法接收私信")
    }

    func testDMMarkReadSendsTimestampAndNonceOnly() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: "{\"code\": 0, \"data\": {}}")
        }
        let client = makeClient(securityKey: "dm-key")
        let before = Int(Date().timeIntervalSince1970)

        try await client.markDMRead()

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/bff/dm-mark-read-v1")
        let body = requests[0].body
        XCTAssertEqual(body["security_key"] as? String, "dm-key")
        let ts = try XCTUnwrap(body["ts"] as? Int)
        XCTAssertGreaterThanOrEqual(ts, before)
        XCTAssertLessThanOrEqual(ts, Int(Date().timeIntervalSince1970) + 1)
        let nonce = try XCTUnwrap(body["nonce"] as? String)
        XCTAssertEqual(nonce.count, 16)
        XCTAssertTrue(nonce.allSatisfy { $0.isLetter || $0.isNumber })
        XCTAssertNil(body["peer_uid"])
        XCTAssertNil(body["conversation_id"])
    }

    func testDMSendSendsRequiredFieldsAndMapsEnvelopeMessage() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "message": {
                  "message_id": 900,
                  "conversation_id": 501,
                  "sender": {"uid": 42, "nickname": "我"},
                  "content_text": "你好",
                  "created_at": "2026-12-27 10:05:00",
                  "mine": 1
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "dm-key")
        let before = Int(Date().timeIntervalSince1970)

        let sent = try await client.sendDM(peerUID: 77, content: "你好")

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/bff/dm-send-v1")
        let body = requests[0].body
        XCTAssertEqual(body["security_key"] as? String, "dm-key")
        XCTAssertEqual(body["peer_uid"] as? Int, 77)
        XCTAssertEqual(body["content_text"] as? String, "你好")
        let ts = try XCTUnwrap(body["ts"] as? Int)
        XCTAssertGreaterThanOrEqual(ts, before)
        XCTAssertLessThanOrEqual(ts, Int(Date().timeIntervalSince1970) + 1)
        let nonce = try XCTUnwrap(body["nonce"] as? String)
        XCTAssertEqual(nonce.count, 16)
        XCTAssertTrue(nonce.allSatisfy { $0.isLetter || $0.isNumber })
        let clientMessageID = try XCTUnwrap(body["client_msg_id"] as? String)
        let parts = clientMessageID.split(separator: "-", maxSplits: 1).map(String.init)
        XCTAssertEqual(parts.count, 2)
        XCTAssertNotNil(Int(parts[0]))
        XCTAssertGreaterThan(Int(parts[0]) ?? 0, 1_000_000_000_000)
        XCTAssertFalse(parts[1].isEmpty)
        XCTAssertTrue(parts[1].allSatisfy { $0.isLetter || $0.isNumber })

        let message = try XCTUnwrap(sent)
        XCTAssertEqual(message.id, 900)
        XCTAssertEqual(message.conversationID, 501)
        XCTAssertEqual(message.senderUID, 42)
        XCTAssertEqual(message.content, "你好")
        XCTAssertTrue(message.isMine)
        XCTAssertNotNil(message.time)
    }

    func testDMSendMapsDirectObjectAndReturnsNilForEmptyResponse() async throws {
        var call = 0
        MockURLProtocol.handler = { _ in
            call += 1
            if call == 1 {
                return Self.response(json: """
                {
                  "code": 0,
                  "data": {
                    "id": 901,
                    "conversation_id": 501,
                    "sender_uid": 42,
                    "content": "直接返回",
                    "sent_at": "2026-12-27 10:06:00",
                    "from_me": "true"
                  }
                }
                """)
            }
            return Self.response(json: "{\"code\": 0, \"data\": {}}")
        }
        let client = makeClient(securityKey: "dm-key")

        let direct = try await client.sendDM(peerUID: 77, content: "直接返回")
        let empty = try await client.sendDM(peerUID: 77, content: "无返回")

        XCTAssertEqual(direct?.id, 901)
        XCTAssertEqual(direct?.senderUID, 42)
        XCTAssertEqual(direct?.content, "直接返回")
        XCTAssertEqual(direct?.isMine, true)
        XCTAssertNil(empty)
    }

    func testGuestDMRequestsShortCircuitAndWritesRequireLogin() async throws {
        var requestCount = 0
        MockURLProtocol.handler = { _ in
            requestCount += 1
            return Self.response(json: "{\"code\": 0, \"data\": {}}")
        }
        let client = makeClient()

        let conversations = try await client.dmConversations(page: 2, pageSize: 20)
        let messages = try await client.dmMessages(peerUID: 77, page: 1, pageSize: 20)
        try await client.markDMRead()

        XCTAssertTrue(conversations.items.isEmpty)
        XCTAssertEqual(conversations.page, 2)
        XCTAssertFalse(conversations.hasMore)
        XCTAssertTrue(messages.items.isEmpty)
        XCTAssertEqual(messages.page, 1)
        XCTAssertFalse(messages.hasMore)
        XCTAssertEqual(requestCount, 0)

        do {
            _ = try await client.sendDM(peerUID: 77, content: "你好")
            XCTFail("游客发送私信应被拒绝")
        } catch APIError.unauthorized {
        }
        do {
            _ = try await client.dmThreadState(peerUID: 77)
            XCTFail("游客获取私信状态应被拒绝")
        } catch APIError.unauthorized {
        }
        XCTAssertEqual(requestCount, 0)
    }

    func testDMConversationsAdaptsToOneBasedServerPageInfo() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            let captured = try Self.capture(request)
            requests.append(captured)
            let sent = captured.body["page"] as? Int ?? -1
            // Simulates a backend that ignores page=0 and returns the 1-based first page.
            let serverPage = sent <= 1 ? 1 : sent
            let conversationID = serverPage == 1 ? 701 : 702
            let hasNext = serverPage == 1 ? 1 : 0
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {"id": \(conversationID), "peer_uid": \(conversationID), "user": {"uid": \(conversationID), "nickname": "读者\(conversationID)"}}
                ],
                "page_info": {"cur": \(serverPage), "size": 20, "count": 2, "has_next": \(hasNext)}
              }
            }
            """)
        }
        let client = makeClient(securityKey: "dm-key")

        let first = try await client.dmConversations(page: 1, pageSize: 20)
        let second = try await client.dmConversations(page: 2, pageSize: 20)

        XCTAssertEqual(requests.map { $0.body["page"] as? Int }, [0, 2])
        XCTAssertEqual(first.items.map(\.id), [701])
        XCTAssertEqual(second.items.map(\.id), [702])
        XCTAssertEqual(first.items.map(\.id) + second.items.map(\.id), [701, 702], "不应重复或跳过第一页")
        XCTAssertTrue(first.hasMore)
        XCTAssertFalse(second.hasMore)
        XCTAssertEqual(first.page, 1)
        XCTAssertEqual(second.page, 2)
    }

    func testDMMessagesFallsBackToOneBasedPageWhenZeroRejected() async throws {
        var sentPages: [Int] = []
        MockURLProtocol.handler = { request in
            let captured = try Self.capture(request)
            let sent = captured.body["page"] as? Int ?? -1
            sentPages.append(sent)
            if sent == 0 {
                return Self.response(json: """
                {"code": 3, "message": "参数错误"}
                """)
            }
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "items": [],
                "pagination": {"page": \(sent), "page_size": 20, "total": 5, "has_more": 0}
              }
            }
            """)
        }
        let client = makeClient(securityKey: "dm-key")

        let first = try await client.dmMessages(peerUID: 77, page: 1, pageSize: 20)
        _ = try await client.dmMessages(peerUID: 77, page: 2, pageSize: 20)

        XCTAssertEqual(sentPages, [0, 1, 2])
        XCTAssertEqual(first.page, 1)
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
