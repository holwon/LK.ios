import XCTest
@testable import Fuyue

@MainActor
final class ReaderSettingsAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testReaderSettingsMapsServerFields() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/api/bff/my-reader-settings-v1")
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "font_size": 22,
                "line_height": 1.6,
                "theme": "dark",
                "traditional_chinese": 1,
                "content_width": "wide"
              }
            }
            """)
        }

        let settings = try await makeClient().readerSettings()

        XCTAssertEqual(settings?.fontSize, 22)
        XCTAssertEqual(settings?.lineHeight, 1.6)
        XCTAssertEqual(settings?.theme, .dark)
        XCTAssertEqual(settings?.contentWidth, .wide)
        XCTAssertEqual(settings?.traditionalChinese, true)
    }

    func testSaveReaderSettingsSendsServerFields() async throws {
        var body: [String: Any] = [:]
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/api/bff/save-my-reader-settings-v1")
            body = try Self.bodyJSON(request)
            return Self.response(json: #"{"code":0,"data":{}}"#)
        }

        try await makeClient().saveReaderSettings(
            ReaderSettings(
                fontSize: 20,
                lineHeight: 1.8,
                theme: .paper,
                contentWidth: .narrow,
                traditionalChinese: true
            )
        )

        XCTAssertEqual(body["font_size"] as? Double, 20)
        XCTAssertEqual(body["line_height"] as? Double, 1.8)
        XCTAssertEqual(body["theme"] as? String, "paper")
        XCTAssertEqual(body["content_width"] as? String, "narrow")
        XCTAssertEqual(body["traditional_chinese"] as? Int, 1)
        XCTAssertEqual(body["page_mode"] as? String, "page")
    }

    func testSaveHistorySendsReadingAnchorFields() async throws {
        var body: [String: Any] = [:]
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/api/new-content-read/save-book-history")
            body = try Self.bodyJSON(request)
            return Self.response(json: #"{"code":0,"data":{}}"#)
        }
        let progress = ReadingProgress(
            bookID: 1,
            chapterID: 7,
            volumeID: 2,
            coordinateVersion: "reading-text-v1",
            bodyVersion: 3,
            textSha256: "sha-3",
            absoluteTextOffset: 88,
            progressPercent: 42,
            anchorAvailable: true,
            updatedAt: Date(timeIntervalSince1970: 100)
        )

        try await makeClient().saveHistory(progress)

        XCTAssertEqual(body["book_id"] as? Int, 1)
        XCTAssertEqual(body["chapter_id"] as? Int, 7)
        XCTAssertEqual(body["volume_id"] as? Int, 2)
        XCTAssertEqual(body["coordinate_version"] as? String, "reading-text-v1")
        XCTAssertEqual(body["body_version"] as? Int, 3)
        XCTAssertEqual(body["text_sha256"] as? String, "sha-3")
        XCTAssertEqual(body["absolute_text_offset"] as? Int, 88)
        XCTAssertEqual(body["progress_percent"] as? Double, 42)
        XCTAssertEqual(body["resume_protocol"] as? String, "reading-text-v1")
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

    private static func response(json: String) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(
            url: URL(string: "https://example.test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, Data(json.utf8))
    }
}
