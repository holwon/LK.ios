import XCTest

final class ReaderBackGestureUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testEdgeSwipeFromLeftReturnsToDetail() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let detail = try openReader(app)

        let startPoint = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
        let endPoint = app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
        startPoint.press(forDuration: 0.05, thenDragTo: endPoint)

        XCTAssertTrue(detail.waitForExistence(timeout: 5), "左边缘右滑应返回详情页")
    }

    @MainActor
    func testContentSwipeDoesNotExitReader() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let detail = try openReader(app)

        let pager = app.descendants(matching: .any)["reader-pager"]
        let startPoint = pager.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        let endPoint = pager.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        startPoint.press(forDuration: 0.05, thenDragTo: endPoint)
        sleep(1)

        XCTAssertTrue(pager.exists, "页面中部右滑应翻页而不是退出阅读器")
        XCTAssertFalse(detail.exists, "页面中部右滑不应返回详情页")
    }

    @MainActor
    private func openReader(_ app: XCUIApplication) throws -> XCUIElement {
        let firstCard = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'discover-book-'"))
            .firstMatch
        guard firstCard.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        firstCard.tap()

        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }
        let start = app.buttons["book-detail-start-reading"]
        guard start.waitForExistence(timeout: 10) else {
            throw XCTSkip("详情页没有阅读入口")
        }
        start.tap()

        let pager = app.descendants(matching: .any)["reader-pager"]
        guard pager.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }
        return detail
    }
}
