import XCTest
@testable import LKS

@MainActor
final class ReaderPaginationViewModelTests: XCTestCase {
    func testPageLabelAndSliderFollowCurrentPage() {
        let viewModel = ReaderPaginationViewModel()
        viewModel.configure(
            pages: [page(0, anchor: 0..<100), page(1, anchor: 100..<200), page(2, anchor: 200..<300)],
            chapterID: 1,
            canGoPreviousChapter: false,
            canGoNextChapter: false,
            entry: .start
        )

        XCTAssertEqual(viewModel.pageNumberText, "第 1 / 3 页")
        XCTAssertEqual(viewModel.sliderValue, 0)
        XCTAssertEqual(viewModel.sliderRange, 0...2)

        viewModel.goToPage(2)

        XCTAssertEqual(viewModel.pageNumberText, "第 3 / 3 页")
        XCTAssertEqual(viewModel.sliderValue, 2)
        XCTAssertEqual(viewModel.progress, 1)
    }

    func testGoToPageClampsOutOfRangeValues() {
        let viewModel = ReaderPaginationViewModel()
        viewModel.configure(
            pages: [page(0, anchor: 0..<100), page(1, anchor: 100..<200), page(2, anchor: 200..<300)],
            chapterID: 1,
            canGoPreviousChapter: false,
            canGoNextChapter: false,
            entry: .start
        )

        viewModel.goToPage(-10)
        XCTAssertEqual(viewModel.currentPageIndex, 0)

        viewModel.goToPage(99)
        XCTAssertEqual(viewModel.currentPageIndex, 2)
    }

    func testAdvanceAtLastPageRequestsNextChapterAndResetsToFirstPage() {
        let viewModel = ReaderPaginationViewModel()
        viewModel.configure(
            pages: [page(0, anchor: 0..<100), page(1, anchor: 100..<200), page(2, anchor: 200..<300)],
            chapterID: 1,
            canGoPreviousChapter: false,
            canGoNextChapter: true,
            entry: .start
        )
        viewModel.goToPage(2)

        XCTAssertEqual(viewModel.advance(), .nextChapter)

        viewModel.configure(
            pages: [page(0, anchor: 0..<80), page(1, anchor: 80..<160)],
            chapterID: 2,
            canGoPreviousChapter: true,
            canGoNextChapter: false,
            entry: .start
        )

        XCTAssertEqual(viewModel.currentPageIndex, 0)
        XCTAssertEqual(viewModel.pageNumberText, "第 1 / 2 页")
        XCTAssertEqual(viewModel.chapterID, 2)
    }

    func testRetreatAtFirstPageRequestsPreviousChapterAndLandsOnLastPage() {
        let viewModel = ReaderPaginationViewModel()
        viewModel.configure(
            pages: [page(0, anchor: 0..<80), page(1, anchor: 80..<160)],
            chapterID: 2,
            canGoPreviousChapter: true,
            canGoNextChapter: false,
            entry: .start
        )

        XCTAssertEqual(viewModel.retreat(), .previousChapter)

        viewModel.configure(
            pages: [page(0, anchor: 0..<100), page(1, anchor: 100..<200), page(2, anchor: 200..<300)],
            chapterID: 1,
            canGoPreviousChapter: false,
            canGoNextChapter: true,
            entry: .end
        )

        XCTAssertEqual(viewModel.currentPageIndex, 2)
        XCTAssertEqual(viewModel.pageNumberText, "第 3 / 3 页")
    }

    func testAdvanceWithoutNextChapterStaysOnLastPage() {
        let viewModel = ReaderPaginationViewModel()
        viewModel.configure(
            pages: [page(0, anchor: 0..<100), page(1, anchor: 100..<200)],
            chapterID: 1,
            canGoPreviousChapter: false,
            canGoNextChapter: false,
            entry: .start
        )
        viewModel.goToPage(1)

        XCTAssertEqual(viewModel.advance(), .none)
        XCTAssertEqual(viewModel.currentPageIndex, 1)
    }

    func testRepaginationPreservesAnchorOffset() {
        let viewModel = ReaderPaginationViewModel()
        viewModel.configure(
            pages: [page(0, anchor: 0..<100), page(1, anchor: 100..<200), page(2, anchor: 200..<300)],
            chapterID: 1,
            canGoPreviousChapter: false,
            canGoNextChapter: false,
            entry: .start
        )
        viewModel.goToPage(1)

        viewModel.configure(
            pages: [page(0, anchor: 0..<50), page(1, anchor: 50..<150), page(2, anchor: 150..<300)],
            chapterID: 1,
            canGoPreviousChapter: false,
            canGoNextChapter: false,
            entry: .preserve
        )

        XCTAssertEqual(viewModel.currentPageIndex, 1)
        XCTAssertEqual(viewModel.currentPage?.anchorRange, 50..<150)
    }

    func testUpdateChapterNavigationOnlyUpdatesNavigationFlags() {
        let viewModel = ReaderPaginationViewModel()
        viewModel.configure(
            pages: [page(0, anchor: 0..<100), page(1, anchor: 100..<200), page(2, anchor: 200..<300)],
            chapterID: 1,
            canGoPreviousChapter: false,
            canGoNextChapter: false,
            entry: .start
        )
        viewModel.goToPage(2)
        let pagesBefore = viewModel.pages
        let layoutVersionBefore = viewModel.layoutVersion

        viewModel.updateChapterNavigation(canGoPreviousChapter: true, canGoNextChapter: true)

        XCTAssertTrue(viewModel.canGoPreviousChapter)
        XCTAssertTrue(viewModel.canGoNextChapter)
        XCTAssertEqual(viewModel.pages, pagesBefore)
        XCTAssertEqual(viewModel.layoutVersion, layoutVersionBefore)
        XCTAssertEqual(viewModel.currentPageIndex, 2)
        XCTAssertEqual(viewModel.chapterID, 1)

        viewModel.updateChapterNavigation(canGoPreviousChapter: false, canGoNextChapter: true)

        XCTAssertFalse(viewModel.canGoPreviousChapter)
        XCTAssertTrue(viewModel.canGoNextChapter)
        XCTAssertEqual(viewModel.pages, pagesBefore)
        XCTAssertEqual(viewModel.layoutVersion, layoutVersionBefore)
        XCTAssertEqual(viewModel.currentPageIndex, 2)
    }

    private func page(_ index: Int, anchor: Range<Int>) -> ReaderPage {
        ReaderPage(
            index: index,
            lines: [ReaderLine(text: "第\(index + 1)页", anchorRange: anchor)],
            images: [],
            anchorRange: anchor,
            text: "第\(index + 1)页"
        )
    }
}
