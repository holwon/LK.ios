import XCTest
@testable import LKS

final class ReaderPrototypeStateTests: XCTestCase {
    func testTapZonesUseConfiguredRatio() {
        let config = ReaderPrototypeConfig(tap: .twentyFive)
        var state = ReaderPrototypeState(config: config)

        XCTAssertEqual(state.tap(x: 99, width: 402), .none)
        XCTAssertEqual(state.pageIndex, 0)

        XCTAssertEqual(state.tap(x: 102, width: 402), .toggleChrome)
        XCTAssertFalse(state.isChromeVisible)
        state.toggleChrome()

        XCTAssertEqual(state.tap(x: 300, width: 402), .toggleChrome)
        XCTAssertFalse(state.isChromeVisible)
        state.toggleChrome()

        XCTAssertEqual(state.tap(x: 302, width: 402), .nextPage)
        XCTAssertEqual(state.pageIndex, 1)
        XCTAssertEqual(state.tap(x: 50, width: 402), .previousPage)
        XCTAssertEqual(state.pageIndex, 0)
    }

    func testPageBoundaryCrossesChapterAndPreservesPageRules() {
        let config = ReaderPrototypeConfig()
        var state = ReaderPrototypeState(config: config)
        state.goToPage(state.pageCount - 1)

        XCTAssertEqual(state.nextPage(), true)
        XCTAssertEqual(state.chapterIndex, 1)
        XCTAssertEqual(state.pageIndex, 0)

        XCTAssertEqual(state.previousPage(), true)
        XCTAssertEqual(state.chapterIndex, 0)
        XCTAssertEqual(state.pageIndex, state.pageCount - 1)
    }

    func testJumpInputValidationAndClamping() {
        var state = ReaderPrototypeState(config: ReaderPrototypeConfig(jump: .input))
        state.goToPage(-10)
        XCTAssertEqual(state.pageIndex, 0)
        state.goToPage(99)
        XCTAssertEqual(state.pageIndex, state.pageCount - 1)

        state.pageInput = "0"
        XCTAssertFalse(state.setPageFromInput())
        XCTAssertEqual(state.toastMessage, "请输入 1 到 12 之间的页码")

        state.pageInput = "13"
        XCTAssertFalse(state.setPageFromInput())

        state.pageInput = "9"
        XCTAssertTrue(state.setPageFromInput())
        XCTAssertEqual(state.pageIndex, 8)
        XCTAssertEqual(state.pageNumberText, "第 9 / 12 页")
    }

    func testModeSwitchShowsChromeAndScrollTapOnlyTogglesChrome() {
        var state = ReaderPrototypeState(config: ReaderPrototypeConfig(mode: .paged))
        state.toggleChrome()
        XCTAssertFalse(state.isChromeVisible)

        state.switchMode()
        XCTAssertEqual(state.mode, .scroll)
        XCTAssertTrue(state.isChromeVisible)
        XCTAssertEqual(state.tap(x: 10, width: 402), .none)
        XCTAssertEqual(state.pageIndex, 0)
        XCTAssertEqual(state.tap(x: 201, width: 402), .toggleChrome)
        XCTAssertFalse(state.isChromeVisible)
    }

    func testBookmarkAndSelectionMenuState() {
        var state = ReaderPrototypeState(config: ReaderPrototypeConfig())
        state.toggleBookmark()
        XCTAssertTrue(state.isBookmarked)
        XCTAssertEqual(state.toastMessage, "已添加书签")
        state.toggleBookmark()
        XCTAssertFalse(state.isBookmarked)
        XCTAssertEqual(state.toastMessage, "已取消书签")

        state.showSelectionMenu()
        XCTAssertTrue(state.selectionMenuVisible)
        state.dismissSelectionMenu()
        XCTAssertFalse(state.selectionMenuVisible)
    }
}
