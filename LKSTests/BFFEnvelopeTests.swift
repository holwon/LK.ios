import XCTest
@testable import LKS

@MainActor
final class BFFEnvelopeTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testCodeZeroDecodesListAndPagination() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/api/bff/home-feed-v1")
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {"book_id": 1, "title": "测试书", "author_name": "作者甲", "word_count": 1200}
                ],
                "pagination": {"page": 1, "page_size": 20, "total": 1, "page_count": 1}
              }
            }
            """)
        }

        let page = try await makeClient().homeFeed(channel: .hot, page: 1, pageSize: 20)

        XCTAssertEqual(page.books.count, 1)
        XCTAssertEqual(page.books.first?.title, "测试书")
        XCTAssertEqual(page.books.first?.authorName, "作者甲")
        XCTAssertFalse(page.hasNext)
    }

    func testBusinessErrorCodeMapsToBusinessError() async {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 5001, "message": "内容不存在或已删除"}
            """)
        }

        do {
            _ = try await makeClient().homeFeed(channel: .hot, page: 1, pageSize: 20)
            XCTFail("应当抛出业务错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .business(code: 5001, message: "内容不存在或已删除"))
            XCTAssertEqual(error.userMessage, "内容不存在或已删除")
        } catch {
            XCTFail("错误类型不正确：\(error)")
        }
    }

    func testNetworkErrorMapsToNetworkError() async {
        MockURLProtocol.handler = { _ in
            throw URLError(.notConnectedToInternet)
        }

        do {
            _ = try await makeClient().homeFeed(channel: .hot, page: 1, pageSize: 20)
            XCTFail("应当抛出网络错误")
        } catch let error as APIError {
            guard case .network = error else {
                XCTFail("错误类型不正确：\(error)")
                return
            }
        } catch {
            XCTFail("错误类型不正确：\(error)")
        }
    }

    func testPageInfoAndCardsCompatibility() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "cards": [
                  {
                    "book_id": 2,
                    "title": "卡片书",
                    "author_name": "作者乙",
                    "cover_url": "https://example.test/cover.jpg",
                    "rating": {"score": 8.6, "score_10": 8.6, "stars_average": 4.3},
                    "stats": {"volume_count": 3, "chapter_count": 30, "word_count": 50000}
                  }
                ],
                "page_info": {"count": 40, "size": 20, "cur": 1, "has_next": true}
              }
            }
            """)
        }

        let page = try await makeClient().homeFeed(channel: .hot, page: 1, pageSize: 20)

        XCTAssertEqual(page.books.count, 1)
        XCTAssertEqual(page.books.first?.title, "卡片书")
        XCTAssertNotNil(page.books.first?.coverURL)
        XCTAssertEqual(page.books.first?.wordCount, 50000)
        XCTAssertEqual(page.books.first?.volumeCount, 3)
        XCTAssertEqual(page.books.first?.ratingScore, 8.6)
        XCTAssertEqual(page.page, 1)
        XCTAssertEqual(page.pageSize, 20)
        XCTAssertEqual(page.total, 40)
        XCTAssertTrue(page.hasNext)
    }

    func testCode8InvokesSessionExpiredHandlerBeforeThrowingUnauthorized() async {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 8, "message": "请登录"}
            """)
        }
        let client = makeClient()
        let flag = ExpiredFlag()
        client.setUnauthorizedHandler { await flag.mark() }

        do {
            _ = try await client.homeFeed(channel: .hot, page: 1, pageSize: 20)
            XCTFail("code 8 应抛出 unauthorized")
        } catch APIError.unauthorized {
        } catch {
            XCTFail("错误类型不正确：\(error)")
        }

        let called = await flag.value
        XCTAssertTrue(called)
    }

    private func makeClient() -> BFFAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return BFFAPIClient(
            baseURL: URL(string: "https://example.test")!,
            session: URLSession(configuration: configuration)
        )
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

private actor ExpiredFlag {
    private(set) var value = false

    func mark() {
        value = true
    }
}
