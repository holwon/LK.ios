import Foundation
import XCTest
@testable import LKS

final class V3ContractMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testSignInDetailMapsGuestFieldsAndRewards() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "enabled": 1,
                "type": "sign_in",
                "title": "新手签到",
                "sub_title": "连续 7 天领轻币",
                "status": "guest",
                "button_text": "登录后签到",
                "button_action": "login",
                "claimable": 0,
                "claimed": 0,
                "progress": 1,
                "total_progress": 7,
                "current_day": 1,
                "campaign_key": "new_user_7day_sign_v1",
                "rewards": [
                  {"day": 1, "reward_amount": 10, "claimed": 0, "claimable": 0},
                  {"day": 7, "reward_amount": 88, "claimed": 0, "claimable": 0}
                ],
                "last_success_date": "",
                "server_time": "2026-12-28 10:25:26"
              }
            }
            """)
        }
        let client = makeClient()

        let detail = try await client.signInDetail()

        XCTAssertEqual(detail.title, "新手签到")
        XCTAssertEqual(detail.subtitle, "连续 7 天领轻币")
        XCTAssertEqual(detail.status, "guest")
        XCTAssertFalse(detail.isSignedToday)
        XCTAssertFalse(detail.isClaimableToday)
        XCTAssertEqual(detail.rewards.count, 2)
        XCTAssertEqual(detail.rewards[0].rewardAmount, 10)
        XCTAssertEqual(detail.rewards[1].day, 7)
        XCTAssertEqual(detail.currentDay, 1)
        XCTAssertNotNil(detail.serverTime)
    }

    func testSignInDetailAlternateSignedWritingsMarkSigned() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 0, "data": {"enabled": 1, "today_signed": true, "rewards": []}}
            """)
        }
        let client = makeClient()

        let detail = try await client.signInDetail()

        XCTAssertTrue(detail.alternateSigned)
        XCTAssertTrue(detail.isSignedToday)
        XCTAssertFalse(detail.isClaimableToday)
    }

    func testSubmitPollVoteSendsContractAndMapsPoll() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "poll": {
                  "poll_id": 41,
                  "question": "下一卷先读哪本",
                  "desc": "投一票",
                  "deadline_at": "2026-12-30 10:00:00",
                  "participant_count": 12,
                  "viewer_voted": 1,
                  "allow_multiple": 0,
                  "vote_options": [
                    {"option_id": 11, "text": "A", "vote_count": 8, "percent": 66.7, "voted": 1},
                    {"option_id": 12, "content": "B", "votes": 4, "ratio": 33.3}
                  ]
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "vote-key")

        let result = try await client.submitPollVote(
            dynamicID: 88,
            optionIDs: ["11"],
            requestID: "poll-vote-88-1766900000000"
        )

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/dynamic/submit-poll-vote-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["dynamic_id"] as? Int, 88)
        XCTAssertEqual(body["option_ids"] as? [String], ["11"])
        XCTAssertEqual(body["request_id"] as? String, "poll-vote-88-1766900000000")
        XCTAssertEqual(body["security_key"] as? String, "vote-key")

        let poll = try XCTUnwrap(result.poll)
        XCTAssertEqual(poll.id, "41")
        XCTAssertEqual(poll.title, "下一卷先读哪本")
        XCTAssertEqual(poll.description, "投一票")
        XCTAssertEqual(poll.participantCount, 12)
        XCTAssertTrue(poll.voted)
        XCTAssertFalse(poll.allowsMultiple)
        XCTAssertEqual(poll.options.count, 2)
        XCTAssertEqual(poll.options[0].text, "A")
        XCTAssertEqual(poll.options[0].voteCount, 8)
        XCTAssertEqual(poll.options[0].selected, true)
        XCTAssertEqual(poll.options[1].text, "B")
        XCTAssertEqual(poll.options[1].voteCount, 4)
    }

    func testPublishRepostSendsContractAndMapsResult() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "dynamic_id": 9001,
                "quote_dynamic_id": 8001,
                "noop": 0,
                "dynamic": {
                  "dynamic_id": 9001,
                  "author": {"uid": 7, "nickname": "星野"},
                  "content": "转发附言",
                  "quote_dynamic": {
                    "dynamic_id": 8001,
                    "author": {"nickname": "原作者"},
                    "summary": "原动态内容",
                    "unavailable": 0
                  }
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "repost-key")

        let result = try await client.publishRepost(
            RepostDraft(quoteDynamicID: 8001, content: "转发附言", topicTags: ["推荐"], requestID: "repost-1766900000000")
        )

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/dynamic/publish-repost-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["quote_dynamic_id"] as? Int, 8001)
        XCTAssertEqual(body["content"] as? String, "转发附言")
        XCTAssertEqual(body["topic_tags"] as? [String], ["推荐"])
        XCTAssertEqual(body["feed_scope"] as? String, "follow")
        XCTAssertEqual(body["request_id"] as? String, "repost-1766900000000")

        XCTAssertTrue(result.didCreate)
        XCTAssertEqual(result.dynamicID, 9001)
        let item = try XCTUnwrap(result.item)
        XCTAssertEqual(item.quoteDynamic?.id, "8001")
        XCTAssertEqual(item.quoteDynamic?.authorName, "原作者")
        XCTAssertEqual(item.quoteDynamic?.summary, "原动态内容")
        XCTAssertFalse(item.quoteDynamic?.unavailable ?? false)
    }

    func testMyMedalCenterMapsEquippedTasksAndShopPage() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "equipped_limit": 5,
                "equipped_count": 1,
                "equipped_items": [
                  {"medal_id": 7, "name": "签到达人", "icon_url": "//img.example.test/m7.png", "is_equipped": 1}
                ],
                "task_medals": [
                  {
                    "group_id": 3,
                    "title": "活跃任务",
                    "description": "完成活跃目标",
                    "items": [
                      {"id": 21, "title": "连签 7 天", "condition_text": "连续签到", "can_claim": 1, "owned": 0}
                    ]
                  }
                ],
                "exchange_medals": {
                  "list": [
                    {"goods_id": 31, "name": "限定头像框", "price": 200, "can_exchange": 1, "img": "https://img.example.test/g31.png"}
                  ],
                  "page_info": {"cur": 1, "size": 24, "count": 1}
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "medal-key")

        let center = try await client.myMedalCenter(page: 1, pageSize: 24)

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/my-medal-center-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["page"] as? Int, 1)
        XCTAssertEqual(body["pageSize"] as? Int, 24)
        XCTAssertEqual(body["security_key"] as? String, "medal-key")

        XCTAssertEqual(center.equippedLimit, 5)
        XCTAssertEqual(center.equippedCount, 1)
        XCTAssertEqual(center.equippedMedals.count, 1)
        XCTAssertEqual(center.equippedMedals[0].name, "签到达人")
        XCTAssertTrue(center.equippedMedals[0].equipped)
        XCTAssertEqual(center.taskGroups.count, 1)
        XCTAssertEqual(center.taskGroups[0].title, "活跃任务")
        XCTAssertEqual(center.taskGroups[0].medals.count, 1)
        XCTAssertEqual(center.taskGroups[0].medals[0].name, "连签 7 天")
        XCTAssertTrue(center.taskGroups[0].medals[0].canClaim)
        XCTAssertEqual(center.shopMedals.count, 1)
        XCTAssertEqual(center.shopMedals[0].price, 200)
        XCTAssertEqual(center.shopTotal, 1)
    }

    func testBookmarksMapsServerRecordsWithIDs() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "id": 555,
                    "chapter_id": 324572,
                    "chapter_title": "第 1 章",
                    "position": 1280,
                    "label": "",
                    "created_at": "2026-12-20 09:00:00"
                  }
                ]
              }
            }
            """)
        }
        let client = makeClient(securityKey: "bookmark-key")

        let bookmarks = try await client.bookmarks(bookID: 1338)

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/get-bookmarks-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(bookmarks.count, 1)
        XCTAssertEqual(bookmarks[0].serverID, "555")
        XCTAssertEqual(bookmarks[0].chapterID, 324572)
        XCTAssertEqual(bookmarks[0].chapterTitle, "第 1 章")
        XCTAssertEqual(bookmarks[0].absoluteTextOffset, 1280)
        XCTAssertNil(bookmarks[0].label)
    }

    func testAddBookmarkRoundsPositionAndReturnsServerID() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: ##"{"code": 0, "data": {"id": 777}}"##)
        }
        let client = makeClient(securityKey: "add-key")

        let identifier = try await client.addBookmark(
            bookID: 1338,
            chapterID: 324572,
            position: 1280,
            label: "第 1 章"
        )

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/add-bookmark-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["position"] as? Int, 1280)
        XCTAssertEqual(body["label"] as? String, "第 1 章")
        XCTAssertEqual(identifier, "777")
    }

    func testHotSearchParsesListAndDeduplicates() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: ##"{"code": 0, "data": {"list": [{"title": "药火煅刀", "badge": "热"}, {"keyword": "药火煅刀"}, {"word": "流转", "url": "https://www.lightnovel.fun/search?q=流转"}]}}"##)
        }
        let client = makeClient()

        let items = try await client.hotSearch()

        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].title, "药火煅刀")
        XCTAssertEqual(items[0].badge, "热")
        XCTAssertEqual(items[1].title, "流转")
        XCTAssertNotNil(items[1].url)
    }

    func testUpdateProfileSendsOnlyProvidedFields() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: #"{"code": 0, "data": {"nickname": "新昵称"}}"#)
        }
        let client = makeClient(securityKey: "profile-key")

        let result = try await client.updateMyProfile(nickname: "新昵称", signature: nil)

        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["nickname"] as? String, "新昵称")
        XCTAssertNil(body["signature"])
        XCTAssertEqual(result.nickname, "新昵称")
    }

    private func makeClient(securityKey: String? = nil) -> BFFAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return BFFAPIClient(
            baseURL: URL(string: "https://example.test/api/pc-proxy")!,
            session: URLSession(configuration: configuration),
            sessionProvider: StaticSessionProvider(key: securityKey)
        )
    }

    private struct CapturedRequest {
        let path: String?
        let body: [String: Any]
    }

    private static func capture(_ request: URLRequest) throws -> CapturedRequest {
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
        let body = try XCTUnwrap(object as? [String: Any])
        return CapturedRequest(path: request.url?.path, body: body)
    }

    private static func response(json: String, statusCode: Int = 200) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(
            url: URL(string: "https://example.test")!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, Data(json.utf8))
    }
}
