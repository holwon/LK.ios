import XCTest
@testable import Fuyue

@MainActor
final class ChapterDocumentMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testChapterParagraphsKeepsSelectionNodeOrder() async throws {
        MockURLProtocol.handler = { request in
            let path = request.url?.path ?? ""
            if path.hasSuffix("get-chapter-detail") {
                return Self.response(json: Self.detailJSON)
            }
            if path.hasSuffix("get-chapter-paragraphs") {
                return Self.response(json: Self.paragraphsJSON)
            }
            throw URLError(.badURL)
        }

        let document = try await makeClient().chapterParagraphs(bookID: 33224, chapterID: 324572)

        XCTAssertEqual(document.id, 324572)
        XCTAssertEqual(document.title, "第二章")
        XCTAssertEqual(document.bodyVersion, 2)
        XCTAssertEqual(document.anchorQuality, .paragraphOnly)
        XCTAssertEqual(document.anchor?.coordinateVersion, "reading-text-v1")
        XCTAssertEqual(document.blocks.count, 3)

        guard case .paragraph(let first) = document.blocks[0] else {
            return XCTFail("第一块应为段落")
        }
        guard case .image(let second) = document.blocks[1] else {
            return XCTFail("第二块应为插图")
        }
        guard case .paragraph(let third) = document.blocks[2] else {
            return XCTFail("第三块应为段落")
        }

        XCTAssertEqual(first.text, "第一段")
        XCTAssertEqual(first.indentEm, 2)
        XCTAssertEqual(first.spacingAfter, 12)
        XCTAssertEqual(second.assetID, 7)
        XCTAssertEqual(second.sourceURL.absoluteString, "https://example.test/a.jpg")
        XCTAssertEqual(second.aspectRatio, 1.5, accuracy: 0.001)
        XCTAssertEqual(third.text, "第二段")
    }

    func testParagraphsFallbackKeepsOrderWhenSelectionNodesMissing() async throws {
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
                    "body_version": 2,
                    "paragraphs": [
                      {"paragraph_no": 1, "block_type": "paragraph", "text": "甲段", "first_line_indent": 0},
                      {"paragraph_no": 2, "block_type": "paragraph", "text": "乙段", "first_line_indent": 0}
                    ]
                  }
                }
                """)
            }
            throw URLError(.badURL)
        }

        let document = try await makeClient().chapterParagraphs(bookID: 33224, chapterID: 324572)

        XCTAssertEqual(document.blocks.count, 2)
        guard case .paragraph(let first) = document.blocks[0],
              case .paragraph(let second) = document.blocks[1]
        else {
            return XCTFail("应按段落顺序渲染")
        }
        XCTAssertEqual(first.text, "甲段")
        XCTAssertEqual(second.text, "乙段")
    }

    func testRubyMarkupIsStrippedAndAnchorsPreserved() async throws {
        let rubyText = "然而现在，他的目光却无法从出现在他面前的<ruby>那<rt>•</rt></ruby><ruby>个<rt>•</rt></ruby>上面离开。"
        let plain = "然而现在，他的目光却无法从出现在他面前的那个上面离开。"
        let detailJSON = """
        {
          "code": 0,
          "data": {
            "chapter_id": 324572,
            "book_id": 33224,
            "title": "第二章",
            "access_type": "public",
            "body_snapshot": {
              "body_version": 2,
              "reading_anchor": {
                "coordinate_version": "reading-text-v1",
                "body_version": 2,
                "text": \(Self.jsonString(plain)),
                "text_sha256": "abc",
                "char_count": \(plain.unicodeScalars.count)
              }
            }
          }
        }
        """
        MockURLProtocol.handler = { request in
            let path = request.url?.path ?? ""
            if path.hasSuffix("get-chapter-detail") {
                return Self.response(json: detailJSON)
            }
            if path.hasSuffix("get-chapter-paragraphs") {
                return Self.response(json: """
                {
                  "code": 0,
                  "data": {
                    "chapter_id": 324572,
                    "book_id": 33224,
                    "chapter_no": 2,
                    "body_version": 2,
                    "selection_text": \(Self.jsonString("\(rubyText)\n「——！」")),
                    "selection_nodes": [
                      {"node_no": 1, "node_type": "paragraph", "selection_start_offset": 0, "selection_end_offset": 33, "text_content": \(Self.jsonString(rubyText))},
                      {"node_no": 2, "node_type": "paragraph", "selection_start_offset": 34, "selection_end_offset": 40, "text_content": "「——<strong>啊</strong>——」"}
                    ]
                  }
                }
                """)
            }
            throw URLError(.badURL)
        }

        let document = try await makeClient().chapterParagraphs(bookID: 33224, chapterID: 324572)

        XCTAssertEqual(document.blocks.count, 2)
        guard case .paragraph(let first) = document.blocks[0],
              case .paragraph(let second) = document.blocks[1]
        else {
            return XCTFail("应解析为两个段落")
        }
        XCTAssertEqual(first.text, plain)
        XCTAssertFalse(first.text.contains("<ruby"))
        XCTAssertFalse(first.text.contains("•"))
        XCTAssertEqual(first.indentEm, 0)
        XCTAssertEqual(first.anchorRange, 0..<33)
        XCTAssertFalse(first.emphasisRanges.isEmpty)
        for range in first.emphasisRanges {
            let scalars = Array(first.text.unicodeScalars)
            let lower = min(range.lowerBound, scalars.count)
            let upper = min(range.upperBound, scalars.count)
            XCTAssertFalse(String(String.UnicodeScalarView(scalars[lower..<upper])).contains("•"))
        }
        XCTAssertEqual(second.text, "「——啊——」")
        XCTAssertEqual(second.emphasisRanges.count, 1)
    }

    func testReaderHTMLParserStripsRubyAnnotationsAndKeepsBoldRanges() {
        let parsed = ReaderHTMLParser.parse("<ruby>断<rt>•</rt></ruby><ruby>变<rt>•</rt></ruby>的<strong>世</strong>界")

        XCTAssertEqual(parsed.text, "断变的世界")
        XCTAssertFalse(parsed.text.contains("•"))
        XCTAssertEqual(parsed.emphasisRanges, [0..<2, 3..<4])
    }

    private func makeClient() -> BFFAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return BFFAPIClient(
            baseURL: URL(string: "https://example.test")!,
            session: URLSession(configuration: configuration)
        )
    }

    private static func jsonString(_ value: String) -> String {
        let data = try! JSONEncoder().encode(value)
        return String(decoding: data, as: UTF8.self)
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
        "locked": 0,
        "unlocked": 1,
        "word_count": 100,
        "body_snapshot": {
          "body_version": 2,
          "char_count": 12,
          "body_text": "第一段\\n第二段",
          "body_html": "<p>第一段</p><p>第二段</p>",
          "reading_anchor": {
            "coordinate_version": "reading-text-v1",
            "body_version": 2,
            "text": "　　第一段\\n　　第二段",
            "text_sha256": "abc",
            "char_count": 12
          }
        },
        "navigation": {
          "prev_chapter": [],
          "next_chapter": {"chapter_id": 324573}
        }
      }
    }
    """

    private static let paragraphsJSON = """
    {
      "code": 0,
      "data": {
        "chapter_id": 324572,
        "book_id": 33224,
        "chapter_no": 2,
        "body_version": 2,
        "selection_text": "第一段[res]ext:abc[/res]第二段",
        "selection_nodes": [
          {
            "node_no": 1,
            "node_type": "paragraph",
            "selection_start_offset": 0,
            "selection_end_offset": 3,
            "text_content": "第一段",
            "first_line_indent": 1,
            "render": {"block_spacing_before": 0, "block_spacing_after": 12, "text_indent_em": 2}
          },
          {
            "node_no": 2,
            "node_type": "image",
            "selection_start_offset": 3,
            "selection_end_offset": 45,
            "asset_id": 7,
            "asset": {
              "source_url": "https://example.test/a.jpg",
              "stored_url": "https://example.test/a.jpg",
              "width": 1200,
              "height": 800
            }
          },
          {
            "node_no": 3,
            "node_type": "paragraph",
            "selection_start_offset": 45,
            "selection_end_offset": 48,
            "text_content": "第二段",
            "render": {"text_indent_em": 2}
          }
        ]
      }
    }
    """
}
