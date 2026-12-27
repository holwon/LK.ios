import XCTest

final class DynamicFeedUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestOpensDynamicFeedFromDiscoverAndDetail() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let entry = app.buttons["discover-dynamic-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        XCTAssertEqual(entry.label, "动态")
        entry.tap()

        let mixed = app.buttons["dynamic-tab-mixed"]
        let follow = app.buttons["dynamic-tab-follow"]
        XCTAssertTrue(mixed.waitForExistence(timeout: 5))
        XCTAssertTrue(follow.exists)
        XCTAssertTrue(mixed.isSelected)

        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'dynamic-card-'"))
            .firstMatch
        let error = app.descendants(matching: .any)["dynamic-feed-error"]
        let empty = app.descendants(matching: .any)["dynamic-feed-empty"]

        let deadline = Date().addingTimeInterval(25)
        while !card.exists && !error.exists && !empty.exists && Date() < deadline {
            usleep(200_000)
        }
        guard card.exists else {
            throw XCTSkip("需要网络加载动态流")
        }

        card.tap()
        let detailBar = app.navigationBars["动态详情"]
        XCTAssertTrue(detailBar.waitForExistence(timeout: 10), "点击动态卡片应进入动态详情")
        let content = app.descendants(matching: .any)["dynamic-detail-body"]
        let title = app.descendants(matching: .any)["dynamic-detail-title"]
        let detailError = app.descendants(matching: .any)["dynamic-detail-error"]
        let detailDeadline = Date().addingTimeInterval(20)
        while !content.exists && !title.exists && !detailError.exists && Date() < detailDeadline {
            usleep(200_000)
        }
        guard content.exists || title.exists else {
            throw XCTSkip("需要网络加载动态详情")
        }
    }

    @MainActor
    func testGuestFollowTabSwitchesSelectionAndShowsLoginPromptOrContent() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let entry = app.buttons["discover-dynamic-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()

        let follow = app.buttons["dynamic-tab-follow"]
        XCTAssertTrue(follow.waitForExistence(timeout: 5))
        follow.tap()
        expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: follow)
        waitForExpectations(timeout: 5)

        let prompt = app.staticTexts["dynamic-feed-follow-login"]
        XCTAssertTrue(prompt.waitForExistence(timeout: 5), "游客关注流应显示登录提示")

        app.buttons["dynamic-tab-mixed"].tap()
        XCTAssertTrue(
            app.buttons["dynamic-tab-mixed"].waitForExistence(timeout: 5)
        )
    }
}
