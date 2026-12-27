import Foundation
import XCTest
@testable import LKS

@MainActor
final class RatingAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testPublishRatingSendsBookLevelIDsAndRatingStars() async throws {
        var requests: [(path: String?, body: [String: Any])] = []
        MockURLProtocol.handler = { request in
            let path = request.url?.path
            requests.append((path, try Self.bodyJSON(request)))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "comment_id": 701,
                "comment": {
                  "comment_id": 701,
                  "comment_type": "rating",
                  "content": "剧情扎实，人物鲜明",
                  "author": {"uid": 42, "nickname": "我"},
                  "rating": {"rating_stars": 5},
                  "isMine": true
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        let published = try await client.publishBookComment(
            CommentDraft(
                bookID: 1338,
                scope: .rating,
                content: "剧情扎实，人物鲜明",
                ratingStars: 5
            )
        )

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/discuss/publish-book-comment")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["security_key"] as? String, "secret-key")
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["volume_id"] as? Int, 0)
        XCTAssertEqual(body["chapter_id"] as? Int, 0)
        XCTAssertEqual(body["root_comment_id"] as? Int, 0)
        XCTAssertEqual(body["reply_comment_id"] as? Int, 0)
        XCTAssertEqual(body["rating_stars"] as? Int, 5)
        XCTAssertEqual(body["read_duration_seconds"] as? Int, 0)
        XCTAssertEqual(body["content"] as? String, "剧情扎实，人物鲜明")

        XCTAssertEqual(published.commentID, 701)
        XCTAssertEqual(published.comment?.ratingStars, 5)
        XCTAssertEqual(published.comment?.commentType, .rating)
    }

    func testRatingListRequestAndResponseMapRatingMetadata() async throws {
        var bodies: [[String: Any]] = []
        MockURLProtocol.handler = { request in
            bodies.append(try Self.bodyJSON(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "comment_id": 701,
                    "root_comment_id": 0,
                    "comment_type": "rating",
                    "content": "剧情扎实，人物鲜明",
                    "publish_time": "2026-12-20 12:00:00",
                    "author": {"uid": 42, "nickname": "我"},
                    "stats": {"like_count": 8, "conversation_count": 2},
                    "interaction_state": {"liked": 1},
                    "reply_count": 2,
                    "reply_preview": [
                      {"comment_id": 702, "root_comment_id": 701, "content": "赞同", "author": {"uid": 43, "nickname": "甲"}}
                    ],
                    "rating": {"rating_stars": 5, "legacy_rate": 9, "read_after_hours_text": "12小时"},
                    "ratingStars": 5
                  }
                ],
                "page_info": {"cur": 1, "size": 20, "count": 25, "has_next": 1},
                "rating_state": {"has_rated": 1, "rating_stars": 5, "comment_id": 701},
                "rating_summary": {
                  "average_rating": 4.97,
                  "rating_count": 90,
                  "rating_displayable": 1,
                  "rating_status": "visible"
                }
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.bookComments(
            query: CommentQuery(scope: .rating, bookID: 1338, page: 1, pageSize: 20, sort: .latest)
        )

        let body = try XCTUnwrap(bodies.first)
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["volume_id"] as? Int, 0)
        XCTAssertEqual(body["chapter_id"] as? Int, 0)
        XCTAssertEqual(body["view"] as? String, "rating")
        XCTAssertEqual(body["comment_sort"] as? String, "latest")
        XCTAssertEqual(body["rating_filter"] as? String, "all")

        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.ratingStars, 5)
        XCTAssertEqual(item.commentType, .rating)
        XCTAssertEqual(item.likeCount, 8)
        XCTAssertTrue(item.liked)
        XCTAssertEqual(item.replyCount, 2)
        XCTAssertEqual(item.replies.map(\.id), [702])
        XCTAssertEqual(page.ratingState, RatingState(hasRated: true, ratingStars: 5, commentID: 701))
        let summary = try XCTUnwrap(page.ratingSummary)
        XCTAssertEqual(summary.average, 4.97)
        XCTAssertEqual(summary.count, 90)
        XCTAssertTrue(summary.displayable)
        XCTAssertTrue(summary.hasRated)
        XCTAssertEqual(summary.myStars, 5)
        XCTAssertEqual(summary.myCommentID, 701)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.total, 25)
    }

    func testInsufficientRatingSummaryIsNotDisplayable() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [],
                "page_info": {"cur": 1, "size": 20, "count": 5, "has_next": 0},
                "rating_state": {"has_rated": 0, "rating_stars": 0, "comment_id": 0},
                "rating_summary": {
                  "average_rating": 4.4,
                  "rating_count": 5,
                  "rating_displayable": 0,
                  "rating_status": "insufficient_rating_count"
                }
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.bookComments(
            query: CommentQuery(scope: .rating, bookID: 33298, page: 1, pageSize: 20, sort: .hot)
        )

        let summary = try XCTUnwrap(page.ratingSummary)
        XCTAssertFalse(summary.displayable)
        XCTAssertNil(summary.average)
        XCTAssertEqual(summary.count, 5)
        XCTAssertEqual(summary.status, "insufficient_rating_count")
        XCTAssertFalse(summary.hasRated)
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
