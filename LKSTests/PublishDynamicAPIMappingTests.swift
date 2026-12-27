import Foundation
import XCTest
@testable import LKS

final class PublishDynamicAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testPublishShortPostSendsSiteContractWithQuoteBookTopicsAndMedia() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "dynamic": {
                  "dynamic_id": 1201,
                  "author": {"uid": 7, "nickname": "星野"},
                  "content": "刚读完这本",
                  "title": "",
                  "summary": "刚读完这本",
                  "topic_tags": ["轻小说", "推荐"],
                  "target_brief": {
                    "book_id": 1338,
                    "title": "测试书",
                    "cover_url": "https://img.example.test/c.png"
                  },
                  "feed_time": "2026-12-27 10:00:00"
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "publish-key")
        let mediaJSON = "[{\"url\":\"https://img.example.test/1.jpg\",\"width\":1600,\"height\":1200,\"res_id\":\"res-1\"}]"
        let draft = DynamicPublishDraft(
            title: "",
            content: "刚读完这本",
            mediaJSON: mediaJSON,
            topicTags: ["轻小说", "推荐"],
            quoteBook: DynamicPublishBook(
                bookID: 1338,
                title: "测试书",
                coverURL: URL(string: "https://img.example.test/c.png"),
                summary: "书籍简介"
            ),
            requestID: "short-post-1766800000000"
        )

        let published = try await client.publishShortPost(draft)

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/dynamic/publish-short-post-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["security_key"] as? String, "publish-key")
        XCTAssertEqual(body["title"] as? String, "")
        XCTAssertEqual(body["summary"] as? String, "刚读完这本")
        XCTAssertEqual(body["content"] as? String, "刚读完这本")
        XCTAssertEqual(body["media_json"] as? String, mediaJSON)
        XCTAssertEqual(body["topic_tags"] as? [String], ["轻小说", "推荐"])
        XCTAssertEqual(body["target_type"] as? String, "book")
        XCTAssertEqual(body["target_id"] as? Int, 1338)
        XCTAssertEqual(body["feed_scope"] as? String, "follow")
        XCTAssertEqual(body["visibility"] as? String, "public")
        XCTAssertEqual(body["request_id"] as? String, "short-post-1766800000000")
        let extensionObject = try XCTUnwrap(body["extension"] as? [String: Any])
        let quoteBook = try XCTUnwrap(extensionObject["quote_book"] as? [String: Any])
        XCTAssertEqual(quoteBook["book_id"] as? Int, 1338)
        XCTAssertEqual(quoteBook["title"] as? String, "测试书")
        XCTAssertEqual(quoteBook["cover_url"] as? String, "https://img.example.test/c.png")
        XCTAssertEqual(quoteBook["summary"] as? String, "书籍简介")

        XCTAssertEqual(published.dynamicID, 1201)
        let item = try XCTUnwrap(published.item)
        XCTAssertEqual(item.id, 1201)
        XCTAssertEqual(item.content, "刚读完这本")
        XCTAssertEqual(item.topics.map(\.name), ["轻小说", "推荐"])
        XCTAssertEqual(item.bookReference?.bookID, 1338)
        XCTAssertEqual(item.bookReference?.title, "测试书")
    }

    func testPublishShortPostWithoutBookOrTopicsOmitsOptionalFields() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "dynamic": {
                  "dynamic_id": 1202,
                  "author": {"uid": 7, "nickname": "星野"},
                  "content": "纯文字",
                  "title": "",
                  "summary": "纯文字"
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "publish-key")
        let draft = DynamicPublishDraft(
            content: "纯文字",
            requestID: "short-post-1"
        )

        let published = try await client.publishShortPost(draft)

        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["media_json"] as? String, "[]")
        XCTAssertEqual(body["target_type"] as? String, "")
        XCTAssertNil(body["target_id"])
        XCTAssertNil(body["extension"])
        XCTAssertNil(body["topic_tags"])
        XCTAssertEqual(body["feed_scope"] as? String, "follow")
        XCTAssertEqual(body["visibility"] as? String, "public")
        XCTAssertEqual(published.dynamicID, 1202)
    }

    func testPublishShortPostUnauthorizedAndMissingDynamicThrow() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 8, "message": "请先登录"}
            """)
        }
        let client = makeClient(securityKey: nil)
        do {
            _ = try await client.publishShortPost(
                DynamicPublishDraft(content: "正文", requestID: "short-post-2")
            )
            XCTFail("应当抛出未登录错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .unauthorized)
        }

        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 0, "data": {}}
            """)
        }
        do {
            _ = try await client.publishShortPost(
                DynamicPublishDraft(content: "正文", requestID: "short-post-3")
            )
            XCTFail("缺少动态数据应报错")
        } catch let error as APIError {
            guard case .decoding = error else {
                return XCTFail("应为 decoding 错误，实际 \(error)")
            }
        }
    }

    func testTopicTagsSendsQueryAndMapsListAndItems() async throws {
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
                    "list": [
                      {"topic_tag_id": 7, "name": "轻小说"},
                      {"id": "9", "name": "推荐", "alias": "rec"},
                      {"name": "  "},
                      "冒险"
                    ]
                  }
                }
                """)
            }
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "items": [
                  {"tag_id": "tag-11", "tag_name": "恋爱"},
                  {"topic_tag_id": 12, "name": "轻小说"}
                ]
              }
            }
            """)
        }
        let client = makeClient()

        let first = try await client.dynamicTopicTags(query: "轻", limit: 50)
        let second = try await client.dynamicTopicTags(query: "", limit: 20)

        XCTAssertEqual(requests.map(\.path), [
            "/api/pc-proxy/api/dynamic/get-topic-tags-v1",
            "/api/pc-proxy/api/dynamic/get-topic-tags-v1"
        ])
        XCTAssertEqual(requests[0].body["q"] as? String, "轻")
        XCTAssertEqual(requests[0].body["limit"] as? Int, 50)
        XCTAssertEqual(requests[1].body["q"] as? String, "")
        XCTAssertEqual(requests[1].body["limit"] as? Int, 20)

        XCTAssertEqual(first.map(\.name), ["轻小说", "推荐", "冒险"])
        XCTAssertEqual(first.map(\.id), ["7", "9", "冒险"])
        XCTAssertEqual(second.map(\.name), ["恋爱", "轻小说"])
        XCTAssertEqual(second.map(\.id), ["tag-11", "12"])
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
