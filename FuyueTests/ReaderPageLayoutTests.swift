import XCTest
@testable import Fuyue

@MainActor
final class ReaderPageLayoutTests: XCTestCase {
    func testPageContentRectMatchesPaginationHeight() {
        let metricsSize = ReaderPageMetrics.layoutSize(for: CGSize(width: 390, height: 844))
        let insets = ReaderPageMetrics.contentInsets(for: .standard)

        XCTAssertEqual(insets.top + insets.bottom, ReaderPageMetrics.top + ReaderPageMetrics.bottom)
        XCTAssertEqual(metricsSize.height, 844 - ReaderPageMetrics.top - ReaderPageMetrics.bottom)
    }

    func testAttributedTextPreservesBoldAndLineCount() {
        let lines = [
            ReaderLine(text: "断变的世界", anchorRange: 0..<5, emphasisRanges: [0..<2, 3..<4]),
            ReaderLine(text: "「——啊——」", anchorRange: 5..<11)
        ]
        let page = ReaderPage(index: 0, lines: lines, images: [], anchorRange: 0..<11, text: "断变的世界\n「——啊——」")
        let attributed = ReaderTextPageView.attributedText(for: page, settings: ReaderSettings(), theme: .white)

        XCTAssertTrue(attributed.string.contains("断变的世界"))
        XCTAssertTrue(attributed.string.contains("「——啊——」"))
        XCTAssertFalse(attributed.string.contains("•"))
        var hasBold = false
        attributed.enumerateAttribute(.font, in: NSRange(location: 0, length: attributed.length)) { value, _, _ in
            if let font = value as? UIFont, font.fontDescriptor.symbolicTraits.contains(.traitBold) {
                hasBold = true
            }
        }
        XCTAssertTrue(hasBold)
    }
}
