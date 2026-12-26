import Foundation
import XCTest
@testable import Fuyue

@MainActor
final class DiscoverAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testEachHomeChannelUsesItsPath() async throws {
        var paths: [String] = []
        MockURLProtocol.handler = { request in
            paths.append(request.url?.path ?? "")
            return Self.response()
        }
        let client = makeClient()

        for channel in HomeChannel.allCases {
            _ = try await client.homeFeed(channel: channel, page: 1, pageSize: 20)
        }

        XCTAssertEqual(
            paths,
            [
                "/api/bff/home-feed-v1",
                "/api/bff/home-recent-updates-feed-v1",
                "/api/bff/home-original-feed-v1",
                "/api/bff/home-fanfic-feed-v1",
                "/api/bff/home-epub-feed-v1",
                "/api/bff/home-lightnovel-feed-v1"
            ]
        )
    }

    func testHomeFeedTranslatesUIPageWithChannelPageBase() async throws {
        var pages: [Int] = []
        MockURLProtocol.handler = { request in
            let body = try Self.bodyJSON(request)
            pages.append(try XCTUnwrap(body["page"] as? Int))
            return Self.response()
        }
        let client = makeClient()

        _ = try await client.homeFeed(channel: .hot, page: 1, pageSize: 20)
        _ = try await client.homeFeed(channel: .recentUpdates, page: 1, pageSize: 20)
        _ = try await client.homeFeed(channel: .recentUpdates, page: 2, pageSize: 20)
        _ = try await client.homeFeed(channel: .lightnovel, page: 3, pageSize: 20)

        XCTAssertEqual(pages, [1, 0, 1, 2])
    }

    func testSearchUsesZeroBasedPageAndForwardsFilters() async throws {
        var bodies: [[String: Any]] = []
        MockURLProtocol.handler = { request in
            bodies.append(try Self.bodyJSON(request))
            return Self.response()
        }
        let client = makeClient()

        _ = try await client.search(
            query: "剑",
            page: 1,
            pageSize: 20,
            channelCode: "original",
            primaryTag: "tag-1"
        )
        _ = try await client.search(
            query: "剑",
            page: 2,
            pageSize: 20,
            channelCode: nil,
            primaryTag: nil
        )

        XCTAssertEqual(bodies[0]["q"] as? String, "剑")
        XCTAssertEqual(bodies[0]["page"] as? Int, 0)
        XCTAssertEqual(bodies[0]["channel_code"] as? String, "original")
        XCTAssertEqual(bodies[0]["primary_tag"] as? String, "tag-1")
        XCTAssertEqual(bodies[1]["page"] as? Int, 1)
        XCTAssertEqual(bodies[1]["channel_code"] as? String, "")
        XCTAssertEqual(bodies[1]["primary_tag"] as? String, "")
    }

    func testRankListSendsScene() async throws {
        var bodies: [[String: Any]] = []
        MockURLProtocol.handler = { request in
            bodies.append(try Self.bodyJSON(request))
            return Self.response()
        }
        let client = makeClient()

        _ = try await client.rankList(scene: .weeklyHot, page: 1, pageSize: 20)
        _ = try await client.rankList(scene: .dailyFresh, page: 2, pageSize: 20)

        XCTAssertEqual(bodies[0]["rank_scene"] as? String, "weekly_hot")
        XCTAssertEqual(bodies[0]["page"] as? Int, 1)
        XCTAssertEqual(bodies[1]["rank_scene"] as? String, "daily_fresh")
        XCTAssertEqual(bodies[1]["page"] as? Int, 2)
    }

    private func makeClient() -> BFFAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return BFFAPIClient(
            baseURL: URL(string: "https://example.test")!,
            session: URLSession(configuration: configuration)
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

    private static func response() -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(
            url: URL(string: "https://example.test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        let json = """
        {
          "code": 0,
          "data": {
            "list": [],
            "pagination": {"page": 1, "page_size": 20, "total": 0, "page_count": 0}
          }
        }
        """
        return (response, Data(json.utf8))
    }
}
