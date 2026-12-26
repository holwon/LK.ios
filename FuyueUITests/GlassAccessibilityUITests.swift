import XCTest

final class GlassAccessibilityUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testTabBarAndCoreScreens() throws {
        let app = XCUIApplication()
        app.launch()

        let discoverTab = app.tabBars.buttons["发现"]
        XCTAssertTrue(discoverTab.waitForExistence(timeout: 10))
        XCTAssertTrue(discoverTab.isHittable)
        XCTAssertEqual(discoverTab.label, "发现")
        XCTAssertTrue(app.tabBars.buttons["书架"].exists)
        XCTAssertTrue(app.tabBars.buttons["我的"].exists)

        attachScreenshot(app, name: "01-discover")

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
        attachScreenshot(app, name: "02-book-detail")

        let start = app.buttons["book-detail-start-reading"]
        guard start.waitForExistence(timeout: 10) else {
            throw XCTSkip("详情页没有阅读入口")
        }
        start.tap()

        let pager = app.descendants(matching: .any)["reader-pager"]
        guard pager.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载章节")
        }

        XCTAssertTrue(app.buttons["reader-bookmark-button"].exists)
        XCTAssertTrue(app.buttons["reader-contents-button"].exists)
        XCTAssertTrue(app.buttons["reader-settings-button"].exists)
        XCTAssertTrue(app.sliders["reader-progress-slider"].exists)
        attachScreenshot(app, name: "03-reader")
    }

    @MainActor
    private func attachScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
