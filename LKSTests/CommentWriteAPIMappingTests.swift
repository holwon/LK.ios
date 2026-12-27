import Foundation
import XCTest
@testable import LKS

@MainActor
final class CommentWriteAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testPublishBookCommentSendsContractOnMainBFF() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {"code": 0, "data": {"comment_id": 9001}}
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        let published = try await client.publishBookComment(
            CommentDraft(
                bookID: 1338,
                scope: .book,
                content: "新评论",
                rootCommentID: 0,
                replyCommentID: 0,
                mentionUIDs: [5, 8],
                mediaJSON: "[{\"url\":\"https://img.example.test/1.jpg\"}]"
            )
        )

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.host, "main.example.test")
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/discuss/publish-book-comment")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["security_key"] as? String, "secret-key")
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["volume_id"] as? Int, 0)
        XCTAssertEqual(body["chapter_id"] as? Int, 0)
        XCTAssertEqual(body["root_comment_id"] as? Int, 0)
        XCTAssertEqual(body["reply_comment_id"] as? Int, 0)
        XCTAssertEqual(body["content"] as? String, "新评论")
        XCTAssertEqual(body["mention_uids"] as? [Int], [5, 8])
        XCTAssertEqual(body["media_json"] as? String, "[{\"url\":\"https://img.example.test/1.jpg\"}]")
        XCTAssertEqual(body["rating_stars"] as? Int, 0)
        XCTAssertEqual(body["read_duration_seconds"] as? Int, 0)

        XCTAssertEqual(published.commentID, 9001)
        XCTAssertNil(published.comment)
    }

    func testPublishBookCommentReplySendsIDsAndMapsNestedComment() async throws {
        var bodies: [[String: Any]] = []
        MockURLProtocol.handler = { request in
            bodies.append(try Self.bodyJSON(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "comment": {
                  "comment_id": 9002,
                  "root_comment_id": 11,
                  "content": "回复内容",
                  "author": {"uid": 42, "nickname": "我"},
                  "isMine": 1,
                  "publish_time": "2026-12-27 10:00:00"
                }
              }
            }
            """)
        }
        let client = makeClient()

        let published = try await client.publishBookComment(
            CommentDraft(
                bookID: 1338,
                scope: .volume(volumeID: 9),
                content: "回复内容",
                rootCommentID: 11,
                replyCommentID: 12
            )
        )

        XCTAssertEqual(bodies.first?["volume_id"] as? Int, 9)
        XCTAssertEqual(bodies.first?["root_comment_id"] as? Int, 11)
        XCTAssertEqual(bodies.first?["reply_comment_id"] as? Int, 12)
        XCTAssertNil(bodies.first?["mention_uids"])
        XCTAssertNil(bodies.first?["media_json"])

        let comment = try XCTUnwrap(published.comment)
        XCTAssertEqual(published.commentID, 9002)
        XCTAssertEqual(comment.id, 9002)
        XCTAssertEqual(comment.content, "回复内容")
        XCTAssertEqual(comment.author.nickname, "我")
        XCTAssertTrue(comment.isMine)
        XCTAssertNotNil(comment.publishedAt)
    }

    func testPublishBookCommentDoesNotRetryWrite() async throws {
        var count = 0
        MockURLProtocol.handler = { _ in
            count += 1
            throw URLError(.timedOut)
        }
        let client = makeClient()

        do {
            _ = try await client.publishBookComment(
                CommentDraft(bookID: 1, content: "失败不重试")
            )
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .timeout)
        }

        XCTAssertEqual(count, 1)
    }

    func testLikeBookCommentSendsZeroRootIDAndMapsResult() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {"code": 0, "data": {"liked": 1, "like_count": 5}}
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        let liked = try await client.likeBookComment(
            bookID: 1338,
            scope: .book,
            commentID: 11,
            like: true
        )

        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/discuss/like-book-comment")
        XCTAssertEqual(body["security_key"] as? String, "secret-key")
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["volume_id"] as? Int, 0)
        XCTAssertEqual(body["chapter_id"] as? Int, 0)
        XCTAssertEqual(body["comment_id"] as? Int, 11)
        XCTAssertEqual(body["root_comment_id"] as? Int, 0)
        XCTAssertEqual(body["act"] as? String, "like")
        XCTAssertEqual(liked, CommentLikeResult(liked: true, likeCount: 5))

        _ = try await client.likeBookComment(bookID: 1338, scope: .rating, commentID: 11, like: false)
        let unlikeBody = try XCTUnwrap(requests.last?.body)
        XCTAssertEqual(unlikeBody["act"] as? String, "unlike")
    }

    func testLikeBookCommentFallsBackToRequestedStateWhenResponseEmpty() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 0, "data": {}}
            """)
        }
        let client = makeClient()

        let result = try await client.likeBookComment(bookID: 1, scope: .book, commentID: 2, like: true)

        XCTAssertTrue(result.liked)
        XCTAssertNil(result.likeCount)
    }

    func testDeleteBookCommentSendsIDsAndDoesNotRetry() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {"code": 0, "data": {}}
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        try await client.deleteBookComment(bookID: 1338, scope: .book, commentID: 11, rootCommentID: 0)
        try await client.deleteBookComment(bookID: 1338, scope: .book, commentID: 12, rootCommentID: 11)

        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/new-content-read/delete-book-comment")
        XCTAssertEqual(requests[0].body["security_key"] as? String, "secret-key")
        XCTAssertEqual(requests[0].body["book_id"] as? Int, 1338)
        XCTAssertEqual(requests[0].body["volume_id"] as? Int, 0)
        XCTAssertEqual(requests[0].body["chapter_id"] as? Int, 0)
        XCTAssertEqual(requests[0].body["comment_id"] as? Int, 11)
        XCTAssertEqual(requests[0].body["root_comment_id"] as? Int, 0)
        XCTAssertEqual(requests[1].body["comment_id"] as? Int, 12)
        XCTAssertEqual(requests[1].body["root_comment_id"] as? Int, 11)

        var attempts = 0
        MockURLProtocol.handler = { _ in
            attempts += 1
            return Self.response(json: """
            {"code": 5001, "message": "内容不存在或已删除"}
            """)
        }
        do {
            try await client.deleteBookComment(bookID: 1338, scope: .book, commentID: 12, rootCommentID: 11)
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .business(code: 5001, message: "内容不存在或已删除"))
        }
        XCTAssertEqual(attempts, 1)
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
