import XCTest
@testable import LKS

final class ReaderTextConverterTests: XCTestCase {
    func testTraditionalSourceDisplaysSimplifiedByDefault() {
        let source = "最終，我決定將查爾斯・德・阿基加魯予以保留。"
        let display = ReaderDisplayText(source: source, indentEm: 2, traditionalChinese: false)

        XCTAssertEqual(display.display, "\u{3000}\u{3000}最终，我决定将查尔斯・德・阿基加鲁予以保留。")
        XCTAssertEqual(display.sourceCodePointOffset(forDisplayUTF16: 2), 0)
        XCTAssertEqual(display.sourceCodePointOffset(forDisplayUTF16: 3), 1)
        XCTAssertEqual(
            display.sourceCodePointOffset(forDisplayUTF16: display.display.utf16.count),
            source.unicodeScalars.count
        )
    }

    func testTraditionalToSimplifiedOffsetsSurviveSurrogatePairs() {
        let source = "A😀最終"
        let display = ReaderDisplayText(source: source, indentEm: 0, traditionalChinese: false)

        XCTAssertEqual(display.display, "A😀最终")
        XCTAssertEqual(display.sourceCodePointOffset(forDisplayUTF16: 0), 0)
        XCTAssertEqual(display.sourceCodePointOffset(forDisplayUTF16: 1), 1)
        XCTAssertEqual(display.sourceCodePointOffset(forDisplayUTF16: 2), 1)
        XCTAssertEqual(display.sourceCodePointOffset(forDisplayUTF16: 3), 2)
        XCTAssertEqual(display.sourceCodePointOffset(forDisplayUTF16: 4), 3)
        XCTAssertEqual(display.sourceCodePointOffset(forDisplayUTF16: 5), 4)
    }

    func testSimplifiedSourceDisplaysTraditionalWhenEnabled() {
        let source = "头发和面条"
        let display = ReaderDisplayText(source: source, indentEm: 0, traditionalChinese: true)

        XCTAssertEqual(display.display, "頭髮和麵條")
    }

    func testSharedCharactersArePreservedWhenConvertingToSimplified() {
        XCTAssertEqual(
            ReaderChineseText.convert("菓子谷胡桃與袴、俱樂部、跤", traditionalChinese: false),
            "菓子谷胡桃与袴、俱乐部、跤"
        )
    }

    func testPhraseContextIsKeptWhenConvertingToSimplified() {
        XCTAssertEqual(
            ReaderChineseText.convert("乾元與乾坤，乾淨", traditionalChinese: false),
            "乾元与乾坤，干净"
        )
    }

    func testSimplifiedSourceStaysUnchangedByDefault() {
        let source = "最终，我决定保留他。"
        XCTAssertEqual(ReaderChineseText.convert(source, traditionalChinese: false), source)

        let paragraph = ParagraphBlock(
            number: 1,
            text: source,
            indentEm: 2,
            spacingBefore: 0,
            spacingAfter: 0,
            anchorRange: 0..<source.unicodeScalars.count
        )
        XCTAssertEqual(paragraph.displayText(traditionalChinese: false), "\u{3000}\u{3000}" + source)
        XCTAssertEqual(paragraph.displayText(traditionalChinese: true), "\u{3000}\u{3000}最終，我決定保留他。")
    }

    func testPaginatorUsesConvertedTextAndKeepsSourceAnchors() {
        let source = "最終，我決定將查爾斯・德・阿基加魯予以保留。"
        let length = source.unicodeScalars.count
        let document = ChapterDocument(
            id: 1,
            bookID: 1,
            volumeID: 1,
            title: "序章",
            chapterNo: 1,
            bodyVersion: 1,
            blocks: [
                .paragraph(
                    ParagraphBlock(
                        number: 1,
                        text: source,
                        indentEm: 0,
                        spacingBefore: 0,
                        spacingAfter: 0,
                        anchorRange: 0..<length
                    )
                )
            ],
            anchor: nil,
            anchorQuality: .none
        )
        let viewport = CGSize(width: 1000, height: 1000)

        let simplifiedPages = CoreTextPaginator().paginate(
            document: document,
            settings: ReaderSettings(traditionalChinese: false),
            size: viewport
        )
        XCTAssertEqual(
            simplifiedPages.flatMap { $0.lines.map(\.text) }.joined(),
            "最终，我决定将查尔斯・德・阿基加鲁予以保留。"
        )
        XCTAssertEqual(simplifiedPages.first?.anchorRange, 0..<length)

        let traditionalPages = CoreTextPaginator().paginate(
            document: document,
            settings: ReaderSettings(traditionalChinese: true),
            size: viewport
        )
        XCTAssertEqual(traditionalPages.flatMap { $0.lines.map(\.text) }.joined(), source)
        XCTAssertEqual(traditionalPages.first?.anchorRange, 0..<length)
    }
}
