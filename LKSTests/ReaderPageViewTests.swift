import UIKit
import XCTest
@testable import LKS

@MainActor
final class ReaderPageViewTests: XCTestCase {
    func testDrawsPaginatedPageWithoutCrashing() {
        let page = ReaderPage(
            index: 0,
            lines: [
                ReaderLine(text: "\u{3000}\u{3000}第一行测试文本", anchorRange: 0..<6),
                ReaderLine(text: "第二行测试文本", anchorRange: 6..<12)
            ],
            images: [],
            anchorRange: 0..<12,
            text: "第一行测试文本\n第二行测试文本"
        )
        let view = ReaderPageView()
        view.frame = CGRect(x: 0, y: 0, width: 375, height: 700)
        view.configure(page: page, settings: ReaderSettings(), theme: .white, imageCache: nil)

        let renderer = UIGraphicsImageRenderer(size: view.bounds.size)
        let image = renderer.image { _ in
            view.draw(view.bounds)
        }

        XCTAssertEqual(image.size, view.bounds.size)
    }
}

@MainActor
final class ReaderNextChapterEntryTests: XCTestCase {
    func testLastPageWithNextChapterShowsEntryAndInvokesNextPage() {
        let controller = makeController(isLastPage: true, canGoNextChapter: true)
        var invoked = false
        controller.onNextPage = { invoked = true }
        _ = controller.view
        let button = nextChapterButton(in: controller)
        XCTAssertNotNil(button)
        XCTAssertEqual(button?.accessibilityLabel, "下一章")
        button?.sendActions(for: .touchUpInside)
        XCTAssertTrue(invoked)
    }


    func testNextChapterEntryUpdatesWhenNavigationResolvesLater() {
        let controller = makeController(isLastPage: true, canGoNextChapter: false)
        _ = controller.view
        XCTAssertNil(nextChapterButton(in: controller))

        controller.updateCanGoNextChapter(true)
        XCTAssertNotNil(nextChapterButton(in: controller))

        controller.updateCanGoNextChapter(false)
        XCTAssertNil(nextChapterButton(in: controller))
    }

    func testNonLastPageOrNoNextChapterHidesEntry() {
        let notLast = makeController(isLastPage: false, canGoNextChapter: true)
        _ = notLast.view
        XCTAssertNil(nextChapterButton(in: notLast))

        let lastWithoutNext = makeController(isLastPage: true, canGoNextChapter: false)
        _ = lastWithoutNext.view
        XCTAssertNil(nextChapterButton(in: lastWithoutNext))
    }

    private func makeController(isLastPage: Bool, canGoNextChapter: Bool) -> ReaderPageViewController {
        let page = ReaderPage(
            index: 0,
            lines: [ReaderLine(text: "末页正文", anchorRange: 0..<4)],
            images: [],
            anchorRange: 0..<4,
            text: "末页正文"
        )
        return ReaderPageViewController(
            page: page,
            settings: ReaderSettings(),
            theme: .white,
            imageCache: nil,
            paragraphs: [],
            hitFlash: nil,
            speechHighlight: nil,
            annotationHighlights: [],
            isLastPage: isLastPage,
            canGoNextChapter: canGoNextChapter,
            onParagraphComment: nil
        )
    }

    private func nextChapterButton(in controller: ReaderPageViewController) -> UIButton? {
        controller.view.subviews
            .compactMap { $0 as? UIButton }
            .first { $0.accessibilityIdentifier == "reader-next-chapter-entry" }
    }
}
