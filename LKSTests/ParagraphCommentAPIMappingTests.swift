import Foundation
import XCTest
@testable import LKS

@MainActor
final class ParagraphCommentAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testParagraphCommentsUsesCommentProxyWithLocatorAndPagination() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "comment_id": 51,
                    "root_comment_id": 0,
                    "comment_type": "topic",
                    "content": "这段有意思",
                    "publish_time": "2026-12-27 10:00:00",
                    "author": {"uid": 7, "nickname": "读者甲"},
                    "stats": {"like_count": 2},
                    "interaction_state": {"liked": 0},
                    "reply_count": 0,
                    "isMine": 0
                  }
                ],
                "page_info": {"cur": 1, "size": 20, "count": 3, "has_next": 1},
                "has_more": 1,
                "comment_count": 3
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.paragraphComments(
            ParagraphCommentQuery(locator: Self.locator, page: 1, pageSize: 20)
        )

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.host, "comment.example.test")
        XCTAssertEqual(requests.first?.path, "/pc-comment-proxy/api/new-content-read/get-paragraph-comments")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["chapter_id"] as? Int, 324572)
        XCTAssertEqual(body["body_version"] as? Int, 3)
        XCTAssertEqual(body["paragraph_no"] as? Int, 5)
        XCTAssertEqual(body["paragraph_hash"] as? String, "hash-abc")
        XCTAssertEqual(body["page"] as? Int, 1)
        XCTAssertEqual(body["pageSize"] as? Int, 20)
        XCTAssertNil(body["security_key"])

        XCTAssertEqual(page.items.map(\.id), [51])
        XCTAssertEqual(page.items.first?.content, "这段有意思")
        XCTAssertEqual(page.items.first?.likeCount, 2)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.commentCount, 3)
        XCTAssertEqual(page.total, 3)
        XCTAssertEqual(page.page, 1)
    }

    func testParagraphCommentsFallsBackToMainBFFOnceWhenProxyFails() async throws {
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
                "list": [{"comment_id": 61, "content": "回退成功", "author": {"uid": 1, "nickname": "甲"}}],
                "page_info": {"cur": 1, "size": 20, "count": 1, "has_next": 0},
                "comment_count": 1
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.paragraphComments(
            ParagraphCommentQuery(locator: Self.locator, page: 1, pageSize: 20)
        )

        XCTAssertEqual(hosts, ["comment.example.test", "main.example.test"])
        XCTAssertEqual(page.items.map(\.id), [61])
        XCTAssertEqual(page.items.first?.content, "回退成功")
        XCTAssertFalse(page.hasMore)
    }

    func testParagraphCommentRepliesSendsCommentID() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [{"comment_id": 71, "root_comment_id": 51, "content": "回复", "author": {"uid": 2, "nickname": "乙"}}],
                "page_info": {"cur": 2, "size": 50, "count": 51, "has_next": 0},
                "has_more": 0
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.paragraphCommentReplies(
            ParagraphCommentReplyQuery(locator: Self.locator, commentID: 51, page: 2, pageSize: 50)
        )

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.host, "comment.example.test")
        XCTAssertEqual(requests.first?.path, "/pc-comment-proxy/api/new-content-read/get-paragraph-comment-replies")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["comment_id"] as? Int, 51)
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["chapter_id"] as? Int, 324572)
        XCTAssertEqual(body["body_version"] as? Int, 3)
        XCTAssertEqual(body["paragraph_no"] as? Int, 5)
        XCTAssertEqual(body["paragraph_hash"] as? String, "hash-abc")
        XCTAssertEqual(body["page"] as? Int, 2)
        XCTAssertEqual(body["pageSize"] as? Int, 50)

        XCTAssertEqual(page.items.map(\.id), [71])
        XCTAssertEqual(page.page, 2)
        XCTAssertFalse(page.hasMore)
    }

    func testPublishParagraphCommentSendsContractOnMainBFF() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {"code": 0, "data": {"comment_id": 9001}}
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        let published = try await client.publishParagraphComment(
            ParagraphCommentDraft(
                locator: Self.locator,
                excerpt: "段落摘录",
                content: "段评内容",
                mentionUIDs: [5, 8]
            )
        )

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.host, "main.example.test")
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/new-content-read/publish-paragraph-comment")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["security_key"] as? String, "secret-key")
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["chapter_id"] as? Int, 324572)
        XCTAssertEqual(body["body_version"] as? Int, 3)
        XCTAssertEqual(body["paragraph_no"] as? Int, 5)
        XCTAssertEqual(body["paragraph_hash"] as? String, "hash-abc")
        XCTAssertEqual(body["paragraph_excerpt"] as? String, "段落摘录")
        XCTAssertEqual(body["content"] as? String, "段评内容")
        XCTAssertEqual(body["mention_uids"] as? [Int], [5, 8])
        XCTAssertEqual(published.commentID, 9001)
        XCTAssertNil(published.comment)
    }

    func testPublishParagraphCommentReplySendsRootAndReplyIDs() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "comment": {
                  "comment_id": 9002,
                  "root_comment_id": 51,
                  "content": "回复内容",
                  "author": {"uid": 42, "nickname": "我"},
                  "isMine": 1
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        let published = try await client.publishParagraphCommentReply(
            ParagraphCommentReplyDraft(
                locator: Self.locator,
                rootCommentID: 51,
                replyToCommentID: 52,
                content: "回复内容",
                mentionUIDs: [7]
            )
        )

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/new-content-read/publish-paragraph-comment-reply")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["security_key"] as? String, "secret-key")
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["chapter_id"] as? Int, 324572)
        XCTAssertEqual(body["body_version"] as? Int, 3)
        XCTAssertEqual(body["paragraph_no"] as? Int, 5)
        XCTAssertEqual(body["paragraph_hash"] as? String, "hash-abc")
        XCTAssertEqual(body["comment_id"] as? Int, 51)
        XCTAssertEqual(body["reply_comment_id"] as? Int, 52)
        XCTAssertEqual(body["content"] as? String, "回复内容")
        XCTAssertEqual(body["mention_uids"] as? [Int], [7])
        XCTAssertEqual(published.commentID, 9002)
        XCTAssertEqual(published.comment?.content, "回复内容")
        XCTAssertEqual(published.comment?.author.nickname, "我")
    }

    func testToggleParagraphCommentVoteSendsLocatorAndAct() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {"code": 0, "data": {"liked": 1, "like_count": 5}}
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        let liked = try await client.toggleParagraphCommentVote(
            ParagraphCommentVote(locator: Self.locator, commentID: 51, like: true)
        )

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/new-content-read/toggle-paragraph-comment-vote")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["security_key"] as? String, "secret-key")
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["chapter_id"] as? Int, 324572)
        XCTAssertEqual(body["body_version"] as? Int, 3)
        XCTAssertEqual(body["paragraph_no"] as? Int, 5)
        XCTAssertEqual(body["paragraph_hash"] as? String, "hash-abc")
        XCTAssertEqual(body["comment_id"] as? Int, 51)
        XCTAssertEqual(body["reply_comment_id"] as? Int, 0)
        XCTAssertEqual(body["act"] as? String, "like")
        XCTAssertEqual(liked, CommentLikeResult(liked: true, likeCount: 5))

        _ = try await client.toggleParagraphCommentVote(
            ParagraphCommentVote(locator: Self.locator, commentID: 51, like: false)
        )
        let unlikeBody = try XCTUnwrap(requests.last?.body)
        XCTAssertEqual(unlikeBody["act"] as? String, "unlike")
    }

    func testToggleParagraphCommentVoteFallsBackToRequestedStateWhenResponseEmpty() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 0, "data": {}}
            """)
        }
        let client = makeClient()

        let result = try await client.toggleParagraphCommentVote(
            ParagraphCommentVote(locator: Self.locator, commentID: 51, like: true)
        )

        XCTAssertTrue(result.liked)
        XCTAssertNil(result.likeCount)
    }

    func testDeleteParagraphCommentSendsLocatorAndIDsWithoutRetry() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {"code": 0, "data": {}}
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        try await client.deleteParagraphComment(
            ParagraphCommentDeleteRequest(locator: Self.locator, commentID: 51, replyToCommentID: 0)
        )
        try await client.deleteParagraphComment(
            ParagraphCommentDeleteRequest(locator: Self.locator, commentID: 52, replyToCommentID: 51)
        )

        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/new-content-read/delete-paragraph-comment")
        XCTAssertEqual(requests[0].body["security_key"] as? String, "secret-key")
        XCTAssertEqual(requests[0].body["book_id"] as? Int, 1338)
        XCTAssertEqual(requests[0].body["chapter_id"] as? Int, 324572)
        XCTAssertEqual(requests[0].body["body_version"] as? Int, 3)
        XCTAssertEqual(requests[0].body["paragraph_no"] as? Int, 5)
        XCTAssertEqual(requests[0].body["paragraph_hash"] as? String, "hash-abc")
        XCTAssertEqual(requests[0].body["comment_id"] as? Int, 51)
        XCTAssertEqual(requests[0].body["reply_comment_id"] as? Int, 0)
        XCTAssertEqual(requests[1].body["comment_id"] as? Int, 52)
        XCTAssertEqual(requests[1].body["reply_comment_id"] as? Int, 51)

        var attempts = 0
        MockURLProtocol.handler = { _ in
            attempts += 1
            return Self.response(json: """
            {"code": 5001, "message": "内容不存在或已删除"}
            """)
        }
        do {
            try await client.deleteParagraphComment(
                ParagraphCommentDeleteRequest(locator: Self.locator, commentID: 52, replyToCommentID: 51)
            )
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .business(code: 5001, message: "内容不存在或已删除"))
        }
        XCTAssertEqual(attempts, 1)
    }

    func testParagraphHashMismatchErrorIsDetected() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 1000, "message": "paragraph_hash_mismatch"}
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        do {
            _ = try await client.publishParagraphComment(
                ParagraphCommentDraft(locator: Self.locator, excerpt: "摘录", content: "段评")
            )
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertTrue(error.isParagraphHashMismatch)
            XCTAssertFalse(APIError.business(code: 1000, message: "没有权限").isParagraphHashMismatch)
        }

        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 5, "error": "paragraph_hash_mismatch"}
            """)
        }
        do {
            _ = try await client.publishParagraphComment(
                ParagraphCommentDraft(locator: Self.locator, excerpt: "摘录", content: "段评")
            )
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertTrue(error.isParagraphHashMismatch)
        }

        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 0, "data": {"error": "paragraph_hash_mismatch"}}
            """)
        }
        do {
            _ = try await client.publishParagraphComment(
                ParagraphCommentDraft(locator: Self.locator, excerpt: "摘录", content: "段评")
            )
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertTrue(error.isParagraphHashMismatch)
        }
    }

    private static let locator = ParagraphCommentLocator(
        bookID: 1338,
        chapterID: 324572,
        bodyVersion: 3,
        paragraphNo: 5,
        paragraphHash: "hash-abc"
    )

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
