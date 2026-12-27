import Foundation
import XCTest
@testable import LKS

@MainActor
final class ReportAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testReportReasonsLoadsFromMainBFFAndMapsRules() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {"code": "spam_ad", "text": "垃圾广告"},
                  {"code": "abuse_harass", "text": "辱骂骚扰"}
                ],
                "supports_block_user": true,
                "reason_text_required": true,
                "reason_text_min_length": 12,
                "reason_text_max_length": 300,
                "reason_text_placeholder": "请详细说明问题"
              }
            }
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        let reasons = try await client.reportReasons()

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.host, "main.example.test")
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/report-reasons-v1")
        XCTAssertEqual(requests.first?.body.isEmpty, true)
        XCTAssertEqual(
            reasons.reasons,
            [
                ReportReason(code: "spam_ad", text: "垃圾广告"),
                ReportReason(code: "abuse_harass", text: "辱骂骚扰")
            ]
        )
        XCTAssertTrue(reasons.supportsBlockUser)
        XCTAssertTrue(reasons.reasonTextRequired)
        XCTAssertEqual(reasons.reasonTextMinLength, 12)
        XCTAssertEqual(reasons.reasonTextMaxLength, 300)
        XCTAssertEqual(reasons.reasonTextPlaceholder, "请详细说明问题")
    }

    func testReportReasonsAppliesDefaultsAndFallbackKeys() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {"reason": "other", "label": "其他"},
                  {"code": "", "text": "缺少 code"},
                  {"code": "dup", "text": "第一条"},
                  {"code": "dup", "text": "重复"}
                ]
              }
            }
            """)
        }
        let client = makeClient()

        let reasons = try await client.reportReasons()

        XCTAssertEqual(reasons.reasons, [ReportReason(code: "other", text: "其他"), ReportReason(code: "dup", text: "第一条")])
        XCTAssertFalse(reasons.supportsBlockUser)
        XCTAssertTrue(reasons.reasonTextRequired)
        XCTAssertEqual(reasons.reasonTextMinLength, 10)
        XCTAssertEqual(reasons.reasonTextMaxLength, 200)
        XCTAssertEqual(reasons.reasonTextPlaceholder, "请具体说明问题（至少10个有效文字）")
    }

    func testSubmitReportMapsBookCommentRootTarget() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {"code": 0, "data": {}}
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        try await client.submitReport(
            ReportDraft(
                target: .bookComment(
                    bookID: 1338,
                    volumeID: 0,
                    commentID: 11,
                    parentID: 0,
                    contentSnapshot: "评论内容"
                ),
                reasonCode: "spam_ad",
                reasonText: "这是垃圾广告内容",
                blockUser: true
            )
        )

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.host, "main.example.test")
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/submit-report-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["security_key"] as? String, "secret-key")
        XCTAssertEqual(body["target_type"] as? String, "book_comment")
        XCTAssertEqual(body["target_id"] as? Int, 11)
        XCTAssertEqual(body["parent_id"] as? Int, 0)
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["volume_id"] as? Int, 0)
        XCTAssertEqual(body["chapter_id"] as? Int, 0)
        XCTAssertEqual(body["dynamic_id"] as? Int, 0)
        XCTAssertEqual(body["reason_code"] as? String, "spam_ad")
        XCTAssertEqual(body["reason_text"] as? String, "这是垃圾广告内容")
        XCTAssertEqual(body["content_snapshot"] as? String, "评论内容")
        XCTAssertEqual(body["block_user"] as? Int, 1)
    }

    func testSubmitReportMapsBookCommentReplyTarget() async throws {
        var bodies: [[String: Any]] = []
        MockURLProtocol.handler = { request in
            bodies.append(try Self.bodyJSON(request))
            return Self.response(json: """
            {"code": 0, "data": {}}
            """)
        }
        let client = makeClient()

        try await client.submitReport(
            ReportDraft(
                target: .bookComment(
                    bookID: 1338,
                    volumeID: 9,
                    commentID: 12,
                    parentID: 11,
                    contentSnapshot: "回复内容"
                ),
                reasonCode: "abuse_harass",
                reasonText: "辱骂骚扰其他读者",
                blockUser: false
            )
        )

        let body = try XCTUnwrap(bodies.first)
        XCTAssertNil(body["security_key"])
        XCTAssertEqual(body["target_type"] as? String, "book_comment")
        XCTAssertEqual(body["target_id"] as? Int, 12)
        XCTAssertEqual(body["parent_id"] as? Int, 11)
        XCTAssertEqual(body["book_id"] as? Int, 1338)
        XCTAssertEqual(body["volume_id"] as? Int, 9)
        XCTAssertEqual(body["block_user"] as? Int, 0)
    }

    func testSubmitReportMapsEveryTargetType() async throws {
        var bodies: [[String: Any]] = []
        MockURLProtocol.handler = { request in
            bodies.append(try Self.bodyJSON(request))
            return Self.response(json: """
            {"code": 0, "data": {}}
            """)
        }
        let client = makeClient()

        let drafts: [ReportDraft] = [
            ReportDraft(target: .book(bookID: 1338, contentSnapshot: "简介"), reasonCode: "r1", reasonText: "说明一", blockUser: false),
            ReportDraft(target: .ratingComment(bookID: 1338, commentID: 21, parentID: 0, contentSnapshot: "评分"), reasonCode: "r2", reasonText: "说明二", blockUser: false),
            ReportDraft(target: .ratingComment(bookID: 1338, commentID: 22, parentID: 21, contentSnapshot: "评分回复"), reasonCode: "r3", reasonText: "说明三", blockUser: false),
            ReportDraft(target: .paragraphComment(bookID: 1338, chapterID: 77, volumeID: 9, commentID: 31, parentID: 30, contentSnapshot: "段评"), reasonCode: "r4", reasonText: "说明四", blockUser: false),
            ReportDraft(target: .dynamic(dynamicID: 500, contentSnapshot: "动态"), reasonCode: "r5", reasonText: "说明五", blockUser: false),
            ReportDraft(target: .dynamicComment(dynamicID: 500, commentID: 61, parentID: 60, contentSnapshot: "动态评论"), reasonCode: "r6", reasonText: "说明六", blockUser: false),
            ReportDraft(target: .user(uid: 42), reasonCode: "r7", reasonText: "说明七", blockUser: false)
        ]
        for draft in drafts {
            try await client.submitReport(draft)
        }

        XCTAssertEqual(bodies.count, drafts.count)

        func assertBody(
            _ index: Int,
            targetType: String,
            targetID: Int,
            parentID: Int = 0,
            bookID: Int = 0,
            volumeID: Int = 0,
            chapterID: Int = 0,
            dynamicID: Int = 0,
            snapshot: String
        ) {
            let body = bodies[index]
            XCTAssertEqual(body["target_type"] as? String, targetType, "index \(index)")
            XCTAssertEqual(body["target_id"] as? Int, targetID, "index \(index)")
            XCTAssertEqual(body["parent_id"] as? Int, parentID, "index \(index)")
            XCTAssertEqual(body["book_id"] as? Int, bookID, "index \(index)")
            XCTAssertEqual(body["volume_id"] as? Int, volumeID, "index \(index)")
            XCTAssertEqual(body["chapter_id"] as? Int, chapterID, "index \(index)")
            XCTAssertEqual(body["dynamic_id"] as? Int, dynamicID, "index \(index)")
            XCTAssertEqual(body["content_snapshot"] as? String, snapshot, "index \(index)")
        }

        assertBody(0, targetType: "book", targetID: 1338, bookID: 1338, snapshot: "简介")
        assertBody(1, targetType: "rating_comment", targetID: 21, bookID: 1338, snapshot: "评分")
        assertBody(2, targetType: "rating_comment", targetID: 22, parentID: 21, bookID: 1338, snapshot: "评分回复")
        assertBody(3, targetType: "paragraph_comment", targetID: 31, parentID: 30, bookID: 1338, volumeID: 9, chapterID: 77, snapshot: "段评")
        assertBody(4, targetType: "dynamic", targetID: 500, dynamicID: 500, snapshot: "动态")
        assertBody(5, targetType: "dynamic_comment", targetID: 61, parentID: 60, dynamicID: 500, snapshot: "动态评论")
        assertBody(6, targetType: "user", targetID: 42, snapshot: "")
    }

    func testSubmitReportDoesNotRetryWrite() async throws {
        var attempts = 0
        MockURLProtocol.handler = { _ in
            attempts += 1
            throw URLError(.timedOut)
        }
        let client = makeClient()

        do {
            try await client.submitReport(
                ReportDraft(
                    target: .bookComment(bookID: 1338, commentID: 11),
                    reasonCode: "spam_ad",
                    reasonText: "这是垃圾广告内容"
                )
            )
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .timeout)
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
