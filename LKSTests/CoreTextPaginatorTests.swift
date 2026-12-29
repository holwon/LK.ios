import XCTest
@testable import LKS

final class CoreTextPaginatorTests: XCTestCase {
    private let settings = ReaderSettings(
        fontSize: 18,
        lineHeight: 2.0,
        theme: .white,
        contentWidth: .standard,
        traditionalChinese: false
    )
    private let viewport = CGSize(width: 320, height: 480)

    func testPaginationKeepsEveryCharacterExactlyOnce() {
        let text = String(
            repeating: "LKS 阅读器的分页必须不丢字也不重复，中文断行要按行高装页。",
            count: 40
        )
        let document = makeDocument(blocks: [
            .paragraph(paragraph(text, indentEm: 2, anchorRange: 0..<text.unicodeScalars.count))
        ])

        let pages = CoreTextPaginator().paginate(document: document, settings: settings, size: viewport)

        XCTAssertGreaterThan(pages.count, 1)
        let expected = "\u{3000}\u{3000}" + text
        let actual = pages.flatMap { $0.lines.map(\.text) }.joined()
        XCTAssertEqual(actual, expected)
        XCTAssertEqual(actual.unicodeScalars.count, expected.unicodeScalars.count)
    }

    func testPageNumbersAndPageCountAreStable() {
        let text = String(repeating: "稳定分页测试。", count: 120)
        let document = makeDocument(blocks: [
            .paragraph(paragraph(text, indentEm: 2, anchorRange: 0..<text.unicodeScalars.count))
        ])
        let paginator = CoreTextPaginator()

        let first = paginator.paginate(document: document, settings: settings, size: viewport)
        let second = paginator.paginate(document: document, settings: settings, size: viewport)

        XCTAssertEqual(first, second)
        XCTAssertEqual(first.map(\.index), Array(0..<first.count))
        XCTAssertTrue(first.allSatisfy { !$0.lines.isEmpty })
    }

    func testPageAnchorRangesAdvanceWithContent() {
        let text = String(repeating: "锚点范围测试。", count: 100)
        let document = makeDocument(blocks: [
            .paragraph(paragraph(text, indentEm: 0, anchorRange: 0..<text.unicodeScalars.count))
        ])

        let pages = CoreTextPaginator().paginate(document: document, settings: settings, size: viewport)

        XCTAssertGreaterThan(pages.count, 1)
        XCTAssertEqual(pages.first?.anchorRange.lowerBound, 0)
        XCTAssertEqual(pages.last?.anchorRange.upperBound, text.unicodeScalars.count)
        for (current, next) in zip(pages, pages.dropFirst()) {
            XCTAssertLessThanOrEqual(current.anchorRange.upperBound, next.anchorRange.upperBound)
        }
    }

    func testEmptyParagraphAndImageDoNotCrash() {
        let document = makeDocument(blocks: [
            .paragraph(paragraph("", indentEm: 2, anchorRange: 0..<0)),
            .image(
                ImageBlock(
                    assetID: 7,
                    sourceURL: URL(string: "https://example.test/7.jpg")!,
                    aspectRatio: 2.0,
                    anchorOffset: 0
                )
            ),
            .paragraph(paragraph("正文", indentEm: 2, anchorRange: 0..<2))
        ])

        let pages = CoreTextPaginator().paginate(document: document, settings: settings, size: viewport)

        XCTAssertFalse(pages.isEmpty)
        XCTAssertEqual(pages.flatMap { $0.lines.map(\.text) }.joined(), "\u{3000}\u{3000}正文")
        XCTAssertEqual(pages.flatMap(\.images).map(\.assetID), [7])
    }

    func testContentWidthChangesLineBreaks() {
        let text = String(repeating: "内容宽度应当改变每行可容纳的字数。", count: 30)
        let document = makeDocument(blocks: [
            .paragraph(paragraph(text, indentEm: 2, anchorRange: 0..<text.unicodeScalars.count))
        ])
        let narrow = ReaderSettings(
            fontSize: 18,
            lineHeight: 2.0,
            theme: .white,
            contentWidth: .narrow,
            traditionalChinese: false
        )
        let wide = ReaderSettings(
            fontSize: 18,
            lineHeight: 2.0,
            theme: .white,
            contentWidth: .wide,
            traditionalChinese: false
        )

        let narrowPages = CoreTextPaginator().paginate(document: document, settings: narrow, size: viewport)
        let widePages = CoreTextPaginator().paginate(document: document, settings: wide, size: viewport)

        XCTAssertNotEqual(
            narrowPages.first?.lines.first?.text,
            widePages.first?.lines.first?.text
        )
    }

    func testEmptyDocumentReturnsSingleBlankPage() {
        let document = makeDocument(blocks: [])

        let pages = CoreTextPaginator().paginate(document: document, settings: settings, size: viewport)

        XCTAssertEqual(pages.count, 1)
        XCTAssertTrue(pages[0].lines.isEmpty)
        XCTAssertTrue(pages[0].images.isEmpty)
        XCTAssertTrue(pages[0].text.isEmpty)
    }

    func testLongChapterPaginationIsFastAndComplete() {
        let sentence = "长章节分页性能必须保持稳定，不能因为字数增加而出现明显卡顿。"
        let paragraphText = String(repeating: sentence, count: 8)
        let paragraphCount = 300
        let paragraphLength = paragraphText.unicodeScalars.count
        let blocks = (0..<paragraphCount).map { index in
            let start = index * paragraphLength
            return ReaderBlock.paragraph(
                ParagraphBlock(
                    number: index + 1,
                    text: paragraphText,
                    indentEm: 2,
                    spacingBefore: 0,
                    spacingAfter: 12,
                    anchorRange: start..<(start + paragraphLength)
                )
            )
        }
        let document = makeDocument(blocks: blocks)
        var pages: [ReaderPage] = []

        let elapsed = ContinuousClock().measure {
            pages = CoreTextPaginator().paginate(document: document, settings: settings, size: viewport)
        }

        XCTAssertGreaterThan(paragraphCount * paragraphLength, 60_000)
        XCTAssertGreaterThan(pages.count, 10)
        XCTAssertLessThan(elapsed, .seconds(2))
        XCTAssertEqual(pages.last?.anchorRange.upperBound, paragraphCount * paragraphLength)
    }

    func testAnchorRangeCountsSupplementaryCharacters() {
        let text = "A😀中"
        let document = makeDocument(blocks: [
            .paragraph(paragraph(text, indentEm: 0, anchorRange: 0..<text.unicodeScalars.count))
        ])

        let pages = CoreTextPaginator().paginate(
            document: document,
            settings: settings,
            size: CGSize(width: 1000, height: 480)
        )

        XCTAssertEqual(pages.count, 1)
        XCTAssertEqual(pages[0].lines.first?.anchorRange, 0..<3)
        XCTAssertEqual(pages[0].anchorRange, 0..<3)
    }

    func testLastPageKeepsNaturalLineHeight() throws {
        let text = String(repeating: "末页自然结束，不拉伸行距。", count: 26)
        let document = makeDocument(blocks: [
            .paragraph(paragraph(text, indentEm: 2, anchorRange: 0..<text.unicodeScalars.count))
        ])
        let viewport = CGSize(width: 320, height: 480)

        let pages = CoreTextPaginator().paginate(document: document, settings: settings, size: viewport)

        XCTAssertGreaterThan(pages.count, 1)
        let last = try XCTUnwrap(pages.last)
        let natural = settings.fontSize * settings.lineHeight
        XCTAssertGreaterThan(last.lines.count, 1)
        XCTAssertEqual(last.lines.last?.lineHeight ?? 0, natural, accuracy: 0.01)
        XCTAssertEqual(last.topOffset, 0, accuracy: 0.01)
        XCTAssertEqual(
            pages.flatMap { $0.lines.map(\.text) }.joined(),
            "\u{3000}\u{3000}" + text
        )
    }


    func testSinglePageChapterKeepsNaturalLineHeight() throws {
        let text = "这是一段可以完整放进单页的短正文。"
        let document = makeDocument(blocks: [
            .paragraph(paragraph(text, indentEm: 2, anchorRange: 0..<text.unicodeScalars.count))
        ])
        let viewport = CGSize(width: 320, height: 480)
        let pages = CoreTextPaginator().paginate(document: document, settings: settings, size: viewport)

        XCTAssertEqual(pages.count, 1)
        let page = try XCTUnwrap(pages.first)
        let natural = settings.fontSize * settings.lineHeight
        XCTAssertEqual(page.topOffset, 0, accuracy: 0.01)
        XCTAssertTrue(page.lines.allSatisfy { abs(($0.lineHeight ?? natural) - natural) < 0.01 })
    }

    func testParagraphSpacingDoesNotReduceLinesPerPage() {
        let paragraphText = "短段落测试。"
        let paragraphLength = paragraphText.unicodeScalars.count
        let blocks = (0..<40).map { index -> ReaderBlock in
            let start = index * paragraphLength
            return .paragraph(
                ParagraphBlock(
                    number: index + 1,
                    text: paragraphText,
                    indentEm: 2,
                    spacingBefore: 0,
                    spacingAfter: 12,
                    anchorRange: start..<(start + paragraphLength)
                )
            )
        }
        let document = makeDocument(blocks: blocks)
        let viewport = CGSize(width: 320, height: 480)
        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        let expectedLines = Int(floor(viewport.height / baseLineHeight))

        let pages = CoreTextPaginator().paginate(document: document, settings: settings, size: viewport)

        XCTAssertGreaterThan(pages.count, 1)
        XCTAssertEqual(pages[0].lines.count, expectedLines)
    }

    private func makeDocument(blocks: [ReaderBlock]) -> ChapterDocument {
        ChapterDocument(
            id: 1,
            bookID: 1,
            volumeID: 1,
            title: "第1章",
            chapterNo: 1,
            bodyVersion: 1,
            blocks: blocks,
            anchor: nil,
            anchorQuality: .none
        )
    }

    private func paragraph(
        _ text: String,
        indentEm: Int,
        anchorRange: Range<Int>?
    ) -> ParagraphBlock {
        ParagraphBlock(
            number: 1,
            text: text,
            indentEm: indentEm,
            spacingBefore: 0,
            spacingAfter: 12,
            anchorRange: anchorRange
        )
    }
}
