import XCTest
@testable import LKS

@MainActor
final class ReaderPageLayoutTests: XCTestCase {
    func testPageContentRectMatchesPaginationHeight() {
        let metrics = ReaderPageMetrics.legacy
        let metricsSize = metrics.layoutSize(for: CGSize(width: 390, height: 844))
        let insets = metrics.contentInsets(for: .standard)

        XCTAssertEqual(insets.top + insets.bottom, metrics.top + metrics.bottom)
        XCTAssertEqual(metricsSize.height, 844 - metrics.top - metrics.bottom)
    }


    func testDynamicMetricsDeriveSingleContentRect() {
        let metrics = ReaderPageMetrics(top: 70.8, bottom: 139.8)
        let container = CGSize(width: 402, height: 778)
        let layout = metrics.layoutSize(for: container)
        let insets = metrics.contentInsets(for: .standard)

        XCTAssertEqual(layout.height, container.height - metrics.top - metrics.bottom, accuracy: 0.01)
        XCTAssertEqual(insets.top, metrics.top, accuracy: 0.01)
        XCTAssertEqual(insets.bottom, metrics.bottom, accuracy: 0.01)
        XCTAssertEqual(insets.left, 20)
        XCTAssertEqual(insets.right, 20)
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

    func testNonLastPageLastLineWithinOneLineHeightOfContentBottom() throws {
        let settings = ReaderSettings(
            fontSize: 18,
            lineHeight: 2.0,
            theme: .white,
            contentWidth: .standard,
            traditionalChinese: false
        )
        let screen = CGSize(width: 393, height: 852)
        let layoutSize = ReaderPageMetrics.legacy.layoutSize(for: screen)
        let document = makeDocument(paragraphCount: 40)
        let pages = CoreTextPaginator(justifiesLines: true).paginate(
            document: document,
            settings: settings,
            size: layoutSize
        )
        XCTAssertGreaterThan(pages.count, 1)

        let page = try XCTUnwrap(pages.first)
        let view = makeConfiguredTextPage(page: page, settings: settings, screen: screen)
        let contentRect = view.bounds.inset(by: ReaderPageMetrics.legacy.contentInsets(for: settings.contentWidth))
        let layoutManager = view.textView.layoutManager
        layoutManager.ensureLayout(for: view.textView.textContainer)
        var lastFragment = CGRect.zero
        var glyphIndex = 0
        while glyphIndex < layoutManager.numberOfGlyphs {
            var effective = NSRange(location: 0, length: 0)
            lastFragment = layoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: &effective)
            glyphIndex = NSMaxRange(effective)
        }
        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        let lastLineBottom = view.textView.frame.minY + lastFragment.maxY
        let blank = contentRect.maxY - lastLineBottom

        XCTAssertLessThanOrEqual(blank, baseLineHeight + 1.0)
    }

    func testRendererLineHeightsMatchPaginatorGeometry() throws {
        let settings = ReaderSettings(
            fontSize: 18,
            lineHeight: 2.0,
            theme: .white,
            contentWidth: .standard,
            traditionalChinese: false
        )
        let screen = CGSize(width: 393, height: 852)
        let layoutSize = ReaderPageMetrics.legacy.layoutSize(for: screen)
        let document = makeDocument(paragraphCount: 40)
        let pages = CoreTextPaginator(justifiesLines: true).paginate(
            document: document,
            settings: settings,
            size: layoutSize
        )
        let page = try XCTUnwrap(pages.first)
        let view = makeConfiguredTextPage(page: page, settings: settings, screen: screen)
        let contentRect = view.bounds.inset(by: ReaderPageMetrics.legacy.contentInsets(for: settings.contentWidth))
        let layoutManager = view.textView.layoutManager
        layoutManager.ensureLayout(for: view.textView.textContainer)
        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)

        var fragments: [CGRect] = []
        var glyphIndex = 0
        while glyphIndex < layoutManager.numberOfGlyphs {
            var effective = NSRange(location: 0, length: 0)
            fragments.append(layoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: &effective))
            glyphIndex = NSMaxRange(effective)
        }

        XCTAssertEqual(fragments.count, page.lines.count)
        for index in 1..<fragments.count {
            let pitch = fragments[index].minY - fragments[index - 1].minY
            let expected = page.lines[index - 1].lineHeight ?? baseLineHeight
            XCTAssertEqual(pitch, expected, accuracy: 0.5, "line \(index) pitch should match paginator")
        }
        let lastLineHeight = page.lines.last?.lineHeight ?? baseLineHeight
        let rendererBottom = view.textView.frame.minY + fragments.last!.minY + lastLineHeight
        let paginatorBottom = contentRect.minY + page.lines.reduce(CGFloat(0)) { total, line in
            total + (line.lineHeight ?? baseLineHeight)
        }
        XCTAssertEqual(rendererBottom, paginatorBottom, accuracy: 1.0)
    }

    func testTextKit2LineHeightsMatchPaginatorGeometry() throws {
        let settings = ReaderSettings(
            fontSize: 18,
            lineHeight: 2.0,
            theme: .white,
            contentWidth: .standard,
            traditionalChinese: false
        )
        let screen = CGSize(width: 393, height: 852)
        let layoutSize = ReaderPageMetrics.legacy.layoutSize(for: screen)
        let document = makeDocument(paragraphCount: 40)
        let pages = CoreTextPaginator(justifiesLines: true).paginate(
            document: document,
            settings: settings,
            size: layoutSize
        )
        let page = try XCTUnwrap(pages.first)
        let view = makeConfiguredTextPage(page: page, settings: settings, screen: screen)
        guard let textLayoutManager = view.textView.textLayoutManager else {
            throw XCTSkip("当前文本视图未使用 TextKit 2")
        }
        textLayoutManager.ensureLayout(for: textLayoutManager.documentRange)
        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        var origins: [CGFloat] = []
        textLayoutManager.enumerateTextLayoutFragments(
            from: textLayoutManager.documentRange.location,
            options: [.ensuresLayout]
        ) { fragment in
            for line in fragment.textLineFragments {
                origins.append(fragment.layoutFragmentFrame.minY + line.typographicBounds.minY)
            }
            return true
        }
        XCTAssertEqual(origins.count, page.lines.count)
        for index in 1..<origins.count {
            let pitch = origins[index] - origins[index - 1]
            let expected = page.lines[index - 1].lineHeight ?? baseLineHeight
            XCTAssertEqual(pitch, expected, accuracy: 0.5, "TextKit 2 line \(index) pitch should match paginator")
        }
    }

    private func makeConfiguredTextPage(
        page: ReaderPage,
        settings: ReaderSettings,
        screen: CGSize
    ) -> ReaderTextPageView {
        let view = ReaderTextPageView(frame: CGRect(origin: .zero, size: screen))
        view.configure(page: page, settings: settings, theme: .white)
        view.layoutIfNeeded()
        view.textView.layoutIfNeeded()
        return view
    }

    private func makeDocument(paragraphCount: Int) -> ChapterDocument {
        let paragraphText = "这是一段用于验证分页与渲染几何一致性的正文，包含中文标点。"
        let paragraphLength = paragraphText.unicodeScalars.count
        let blocks = (0..<paragraphCount).map { index -> ReaderBlock in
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
        return ChapterDocument(
            id: 1,
            bookID: 1,
            volumeID: 1,
            title: "测试章节",
            chapterNo: 1,
            bodyVersion: 1,
            blocks: blocks,
            anchor: nil,
            anchorQuality: .none
        )
    }

}
