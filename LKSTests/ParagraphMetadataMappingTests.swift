import XCTest
@testable import LKS

@MainActor
final class ParagraphMetadataMappingTests: XCTestCase {
    private let settings = ReaderSettings(
        fontSize: 18,
        lineHeight: 2.0,
        theme: .white,
        contentWidth: .standard,
        traditionalChinese: false
    )
    private let viewport = CGSize(width: 320, height: 480)

    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testChapterParagraphsMapsSelectionNodeCommentMetadata() async throws {
        MockURLProtocol.handler = { request in
            let path = request.url?.path ?? ""
            if path.hasSuffix("get-chapter-detail") {
                return Self.response(json: Self.detailJSON)
            }
            if path.hasSuffix("get-chapter-paragraphs") {
                return Self.response(json: """
                {
                  "code": 0,
                  "data": {
                    "chapter_id": 324572,
                    "book_id": 33224,
                    "chapter_no": 2,
                    "body_version": 3,
                    "selection_body_version": 4,
                    "selection_nodes": [
                      {
                        "node_no": 1,
                        "node_type": "paragraph",
                        "selection_start_offset": 0,
                        "selection_end_offset": 3,
                        "text_content": "第一段",
                        "selection_hash": "sel-hash-1",
                        "comment_count": 2,
                        "body_version": 3,
                        "selection_body_version": 4
                      },
                      {
                        "node_no": 2,
                        "node_type": "paragraph",
                        "selection_start_offset": 4,
                        "selection_end_offset": 7,
                        "text_content": "第二段"
                      }
                    ]
                  }
                }
                """)
            }
            throw URLError(.badURL)
        }

        let document = try await makeClient().chapterParagraphs(bookID: 33224, chapterID: 324572)

        XCTAssertEqual(document.bodyVersion, 3)
        XCTAssertEqual(document.selectionBodyVersion, 4)
        XCTAssertEqual(document.blocks.count, 2)
        guard case .paragraph(let first) = document.blocks[0],
              case .paragraph(let second) = document.blocks[1]
        else {
            return XCTFail("应解析为两个段落")
        }
        XCTAssertEqual(first.paragraphHash, "sel-hash-1")
        XCTAssertEqual(first.commentCount, 2)
        XCTAssertNil(second.paragraphHash)
        XCTAssertEqual(second.commentCount, 0)
    }

    func testSelectionNodeCommentCountFallsBackToParagraphs() async throws {
        MockURLProtocol.handler = { request in
            let path = request.url?.path ?? ""
            if path.hasSuffix("get-chapter-detail") {
                return Self.response(json: Self.detailJSON)
            }
            if path.hasSuffix("get-chapter-paragraphs") {
                return Self.response(json: """
                {
                  "code": 0,
                  "data": {
                    "chapter_id": 324572,
                    "book_id": 33224,
                    "chapter_no": 2,
                    "selection_nodes": [
                      {
                        "node_no": 54,
                        "node_type": "paragraph",
                        "selection_start_offset": 0,
                        "selection_end_offset": 3,
                        "text_content": "第一段",
                        "comment_count": 0
                      },
                      {
                        "node_no": 55,
                        "node_type": "paragraph",
                        "selection_start_offset": 4,
                        "selection_end_offset": 7,
                        "text_content": "第二段",
                        "comment_count": 3
                      }
                    ],
                    "paragraphs": [
                      { "paragraph_no": 54, "text": "第一段", "comment_count": 1 },
                      { "paragraph_no": 55, "text": "第二段", "comment_count": 2 }
                    ]
                  }
                }
                """)
            }
            throw URLError(.badURL)
        }

        let document = try await makeClient().chapterParagraphs(bookID: 33224, chapterID: 324572)

        guard case .paragraph(let first) = document.blocks[0],
              case .paragraph(let second) = document.blocks[1]
        else {
            return XCTFail("应解析为两个段落")
        }
        XCTAssertEqual(first.commentCount, 1)
        XCTAssertEqual(second.commentCount, 3)
    }

    func testChapterParagraphsFallbackMapsParagraphMetadataAndBodyVersion() async throws {
        MockURLProtocol.handler = { request in
            let path = request.url?.path ?? ""
            if path.hasSuffix("get-chapter-detail") {
                return Self.response(json: Self.detailJSON)
            }
            if path.hasSuffix("get-chapter-paragraphs") {
                return Self.response(json: """
                {
                  "code": 0,
                  "data": {
                    "chapter_id": 324572,
                    "book_id": 33224,
                    "chapter_no": 2,
                    "body_version": 5,
                    "paragraphs": [
                      {
                        "paragraph_no": 1,
                        "block_type": "paragraph",
                        "text": "甲段",
                        "paragraph_hash": "p-hash-1",
                        "comment_count": 3
                      },
                      {
                        "paragraph_no": 2,
                        "block_type": "paragraph",
                        "text": "乙段"
                      }
                    ]
                  }
                }
                """)
            }
            throw URLError(.badURL)
        }

        let document = try await makeClient().chapterParagraphs(bookID: 33224, chapterID: 324572)

        XCTAssertEqual(document.selectionBodyVersion, 5)
        guard case .paragraph(let first) = document.blocks[0],
              case .paragraph(let second) = document.blocks[1]
        else {
            return XCTFail("应按段落顺序渲染")
        }
        XCTAssertEqual(first.paragraphHash, "p-hash-1")
        XCTAssertEqual(first.commentCount, 3)
        XCTAssertNil(second.paragraphHash)
        XCTAssertEqual(second.commentCount, 0)
    }

    func testChapterDocumentDecodesOldCacheFormatWithoutBadgeMetadata() throws {
        let document = makeDocument(blocks: [
            .paragraph(ParagraphBlock(
                number: 1,
                text: "旧缓存段落",
                indentEm: 2,
                spacingBefore: 0,
                spacingAfter: 12,
                anchorRange: 0..<5
            ))
        ])
        let encoded = try JSONEncoder().encode(document)
        let raw = try JSONSerialization.jsonObject(with: encoded)
        var object = try XCTUnwrap(raw as? [String: Any])
        object.removeValue(forKey: "selectionBodyVersion")
        let stripped = Self.stripBadgeKeys(object)
        let oldData = try JSONSerialization.data(withJSONObject: stripped)

        let decoded = try JSONDecoder().decode(ChapterDocument.self, from: oldData)

        XCTAssertEqual(decoded.bodyVersion, 2)
        XCTAssertEqual(decoded.selectionBodyVersion, 2)
        guard case .paragraph(let paragraph) = decoded.blocks.first else {
            return XCTFail("应解析为段落")
        }
        XCTAssertNil(paragraph.paragraphHash)
        XCTAssertEqual(paragraph.commentCount, 0)
    }

    private static func stripBadgeKeys(_ value: Any) -> Any {
        if var dictionary = value as? [String: Any] {
            dictionary.removeValue(forKey: "paragraphHash")
            dictionary.removeValue(forKey: "commentCount")
            for key in dictionary.keys {
                if let nested = dictionary[key] {
                    dictionary[key] = stripBadgeKeys(nested)
                }
            }
            return dictionary
        }
        if let array = value as? [Any] {
            return array.map(stripBadgeKeys)
        }
        return value
    }

    func testParagraphBadgeMetadataDoesNotChangePaginationPages() {
        let text = String(repeating: "段评角标不得改变正文分页与行断。", count: 30)
        let length = text.unicodeScalars.count
        let plain = makeDocument(blocks: [
            .paragraph(ParagraphBlock(
                number: 1,
                text: text,
                indentEm: 2,
                spacingBefore: 0,
                spacingAfter: 12,
                anchorRange: 0..<length
            )),
            .paragraph(ParagraphBlock(
                number: 2,
                text: "第二段正文",
                indentEm: 2,
                spacingBefore: 0,
                spacingAfter: 12,
                anchorRange: (length + 1)..<(length + 1 + 5)
            ))
        ])
        let withBadges = makeDocument(blocks: [
            .paragraph(ParagraphBlock(
                number: 1,
                text: text,
                indentEm: 2,
                spacingBefore: 0,
                spacingAfter: 12,
                anchorRange: 0..<length,
                paragraphHash: "hash-1",
                commentCount: 12
            )),
            .paragraph(ParagraphBlock(
                number: 2,
                text: "第二段正文",
                indentEm: 2,
                spacingBefore: 0,
                spacingAfter: 12,
                anchorRange: (length + 1)..<(length + 1 + 5),
                paragraphHash: "hash-2",
                commentCount: 3
            ))
        ])

        let paginator = CoreTextPaginator(justifiesLines: true)
        let plainPages = paginator.paginate(document: plain, settings: settings, size: viewport)
        let badgePages = paginator.paginate(document: withBadges, settings: settings, size: viewport)

        XCTAssertGreaterThan(plainPages.count, 1)
        XCTAssertEqual(badgePages.count, plainPages.count)
        XCTAssertEqual(badgePages.map(\.index), plainPages.map(\.index))
        XCTAssertEqual(badgePages.map(\.anchorRange), plainPages.map(\.anchorRange))
        XCTAssertEqual(badgePages.map(\.text), plainPages.map(\.text))
        XCTAssertEqual(badgePages.flatMap(\.lines), plainPages.flatMap(\.lines))
    }

    private func makeDocument(blocks: [ReaderBlock]) -> ChapterDocument {
        ChapterDocument(
            id: 324572,
            bookID: 33224,
            volumeID: 7,
            title: "第二章",
            chapterNo: 2,
            bodyVersion: 2,
            blocks: blocks,
            anchor: nil,
            anchorQuality: .none
        )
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

    private static let detailJSON = """
    {
      "code": 0,
      "data": {
        "chapter_id": 324572,
        "book_id": 33224,
        "volume_id": 7,
        "chapter_no": 2,
        "title": "第二章",
        "access_type": "public",
        "body_snapshot": {
          "body_version": 3,
          "reading_anchor": {
            "coordinate_version": "reading-text-v1",
            "body_version": 3,
            "text": "第一段\\n第二段",
            "text_sha256": "abc",
            "char_count": 7
          }
        }
      }
    }
    """
}
