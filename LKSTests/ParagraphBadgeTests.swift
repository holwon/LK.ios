import SwiftUI
import UIKit
import XCTest
@testable import LKS

@MainActor
final class ParagraphBadgeTests: XCTestCase {
    private let settings = ReaderSettings()

    func testBadgeMapperPlacesBadgeAtParagraphEndOnPage() {
        let paragraphs = [
            descriptor(number: 1, range: 0..<10, count: 3),
            descriptor(number: 2, range: 10..<20, count: 0),
            descriptor(number: 3, range: 20..<30, count: 2)
        ]
        let page = ReaderPage(
            index: 0,
            lines: [
                ReaderLine(text: "a", anchorRange: 0..<5),
                ReaderLine(text: "b", anchorRange: 5..<10),
                ReaderLine(text: "c", anchorRange: 10..<15),
                ReaderLine(text: "d", anchorRange: 15..<20),
                ReaderLine(text: "e", anchorRange: 20..<25),
                ReaderLine(text: "f", anchorRange: 25..<30)
            ],
            images: [],
            anchorRange: 0..<30,
            text: "abcdef"
        )

        let placements = ParagraphBadgeMapper.placements(for: page, paragraphs: paragraphs)

        XCTAssertEqual(
            placements,
            [
                ParagraphBadgePlacement(paragraphNo: 1, lineIndex: 1, count: 3),
                ParagraphBadgePlacement(paragraphNo: 3, lineIndex: 5, count: 2)
            ]
        )
    }

    func testBadgeMapperSkipsParagraphThatEndsOnNextPage() {
        let paragraphs = [
            descriptor(number: 1, range: 0..<15, count: 4)
        ]
        let page = ReaderPage(
            index: 0,
            lines: [
                ReaderLine(text: "a", anchorRange: 0..<5),
                ReaderLine(text: "b", anchorRange: 5..<10)
            ],
            images: [],
            anchorRange: 0..<10,
            text: "ab"
        )

        XCTAssertEqual(ParagraphBadgeMapper.placements(for: page, paragraphs: paragraphs), [])
        XCTAssertEqual(
            ParagraphBadgeMapper.lineParagraphNumbers(page: page, paragraphs: paragraphs),
            [1, 1]
        )
    }

    func testBadgeLayoutPlacesAfterShortLineWithoutOverlap() {
        let contentRect = CGRect(x: 20, y: 44, width: 350, height: 600)
        let textRect = CGRect(x: 20, y: 44, width: 80, height: 22)
        let lineRect = CGRect(x: 20, y: 44, width: 350, height: 36)

        let frames = ParagraphBadgeLayout.frames(
            textRect: textRect,
            lineRect: lineRect,
            visualSize: CGSize(width: 20, height: 18),
            contentRect: contentRect,
            viewSize: CGSize(width: 390, height: 700)
        )

        XCTAssertEqual(frames.visual.minX, 104, accuracy: 0.01)
        XCTAssertEqual(frames.visual.midY, textRect.midY, accuracy: 0.01)
        XCTAssertFalse(frames.visual.intersects(textRect))
        XCTAssertEqual(frames.hit.width, 44, accuracy: 0.01)
        XCTAssertEqual(frames.hit.height, 44, accuracy: 0.01)
        XCTAssertEqual(frames.hit.midX, frames.visual.midX, accuracy: 0.01)
        XCTAssertEqual(frames.hit.midY, frames.visual.midY, accuracy: 0.01)
    }

    func testBadgeLayoutFallsBackBelowFullLineWithoutOverlap() {
        let contentRect = CGRect(x: 20, y: 44, width: 350, height: 600)
        let textRect = CGRect(x: 20, y: 44, width: 350, height: 22)
        let lineRect = CGRect(x: 20, y: 44, width: 350, height: 36)

        let frames = ParagraphBadgeLayout.frames(
            textRect: textRect,
            lineRect: lineRect,
            visualSize: CGSize(width: 20, height: 18),
            contentRect: contentRect,
            viewSize: CGSize(width: 390, height: 700)
        )

        XCTAssertGreaterThanOrEqual(frames.visual.minY, textRect.maxY)
        XCTAssertLessThanOrEqual(frames.visual.maxX, contentRect.maxX)
        XCTAssertFalse(frames.visual.intersects(textRect))
        XCTAssertEqual(frames.hit.width, 44, accuracy: 0.01)
    }

    func testBadgeLayoutUsesTrailingMarginWhenEnoughRoom() {
        let contentRect = CGRect(x: 28, y: 44, width: 334, height: 600)
        let textRect = CGRect(x: 28, y: 44, width: 334, height: 22)
        let lineRect = CGRect(x: 28, y: 44, width: 334, height: 36)

        let frames = ParagraphBadgeLayout.frames(
            textRect: textRect,
            lineRect: lineRect,
            visualSize: CGSize(width: 20, height: 18),
            contentRect: contentRect,
            viewSize: CGSize(width: 390, height: 700)
        )

        XCTAssertGreaterThan(frames.visual.minX, contentRect.maxX)
        XCTAssertFalse(frames.visual.intersects(textRect))
        XCTAssertEqual(frames.visual.midY, textRect.midY, accuracy: 0.01)
    }

    func testTextPageViewShowsBadgeAndKeepsTextLayoutUnchanged() {
        let page = ReaderPage(
            index: 0,
            lines: [
                ReaderLine(text: "第一段正文", anchorRange: 0..<5),
                ReaderLine(text: "　第二段正文", anchorRange: 5..<11)
            ],
            images: [],
            anchorRange: 0..<11,
            text: "第一段正文\n第二段正文"
        )
        let paragraphs = [
            descriptor(number: 1, range: 0..<5, count: 3),
            descriptor(number: 2, range: 5..<11, count: 0)
        ]
        let view = ReaderTextPageView()
        view.frame = CGRect(x: 0, y: 0, width: 375, height: 700)
        view.configure(page: page, settings: settings, theme: .white, paragraphs: paragraphs)
        view.layoutIfNeeded()

        let controls = view.subviews.compactMap { $0 as? ParagraphBadgeControl }
        XCTAssertEqual(controls.count, 1)
        let control = controls[0]
        XCTAssertEqual(control.paragraphNo, 1)
        XCTAssertEqual(control.accessibilityLabel, "段评 3 条")
        XCTAssertEqual(control.accessibilityIdentifier, "paragraph-badge-1")
        XCTAssertGreaterThanOrEqual(control.frame.width, 44)
        XCTAssertGreaterThanOrEqual(control.frame.height, 44)
        let textBefore = view.renderedAttributedText?.string

        view.update(paragraphs: [
            descriptor(number: 1, range: 0..<5, count: 5),
            descriptor(number: 2, range: 5..<11, count: 0)
        ])
        view.layoutIfNeeded()

        let updated = view.subviews.compactMap { $0 as? ParagraphBadgeControl }
        XCTAssertEqual(updated.count, 1)
        XCTAssertEqual(updated.first?.accessibilityLabel, "段评 5 条")
        XCTAssertEqual(view.renderedAttributedText?.string, textBefore)

        view.update(paragraphs: [
            descriptor(number: 1, range: 0..<5, count: 0),
            descriptor(number: 2, range: 5..<11, count: 0)
        ])
        XCTAssertTrue(view.subviews.compactMap { $0 as? ParagraphBadgeControl }.isEmpty)
        XCTAssertEqual(view.renderedAttributedText?.string, textBefore)
    }

    func testImagePageViewShowsBadgeAndDrawsWithoutCrashing() {
        let page = ReaderPage(
            index: 0,
            lines: [
                ReaderLine(text: "第一段正文", anchorRange: 0..<5)
            ],
            images: [],
            anchorRange: 0..<5,
            text: "第一段正文"
        )
        let paragraphs = [descriptor(number: 1, range: 0..<5, count: 2)]
        let view = ReaderPageView()
        view.frame = CGRect(x: 0, y: 0, width: 375, height: 700)
        view.configure(
            page: page,
            settings: settings,
            theme: .white,
            imageCache: nil,
            paragraphs: paragraphs
        )
        view.layoutIfNeeded()

        let controls = view.subviews.compactMap { $0 as? ParagraphBadgeControl }
        XCTAssertEqual(controls.count, 1)
        XCTAssertEqual(controls.first?.accessibilityLabel, "段评 2 条")
        XCTAssertGreaterThanOrEqual(controls.first?.frame.width ?? 0, 44)

        let renderer = UIGraphicsImageRenderer(size: view.bounds.size)
        let image = renderer.image { _ in
            view.draw(view.bounds)
        }
        XCTAssertEqual(image.size, view.bounds.size)
    }

    func testScrollParagraphLayoutIsUnchangedWithAndWithoutBadge() {
        let paragraph = ParagraphBlock(
            number: 1,
            text: "第一段正文，用来验证段评角标不会改变滚动模式的段落布局与上下间距。",
            indentEm: 2,
            spacingBefore: 8,
            spacingAfter: 12,
            anchorRange: 0..<30,
            paragraphHash: "hash-1",
            commentCount: 3
        )
        let settings = ReaderSettings()
        let measureSize = CGSize(width: 334, height: 2000)
        let plain = UIHostingController(
            rootView: ReaderScrollParagraphView(
                paragraph: paragraph,
                settings: settings,
                theme: .white,
                commentCount: 0,
                onBadgeTap: {}
            )
        )
        let badged = UIHostingController(
            rootView: ReaderScrollParagraphView(
                paragraph: paragraph,
                settings: settings,
                theme: .white,
                commentCount: 3,
                onBadgeTap: {}
            )
        )

        let plainSize = plain.sizeThatFits(in: measureSize)
        let badgedSize = badged.sizeThatFits(in: measureSize)

        XCTAssertEqual(plainSize.width, badgedSize.width, accuracy: 0.5)
        XCTAssertEqual(plainSize.height, badgedSize.height, accuracy: 0.5)
        XCTAssertGreaterThan(plainSize.height, paragraph.spacingBefore + paragraph.spacingAfter)
    }

    private func descriptor(number: Int, range: Range<Int>, count: Int, hasHash: Bool = true) -> ReaderParagraphDescriptor {
        ReaderParagraphDescriptor(
            number: number,
            anchorRange: range,
            commentCount: count,
            hasHash: hasHash
        )
    }
}
