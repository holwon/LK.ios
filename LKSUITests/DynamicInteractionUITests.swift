import XCTest

final class DynamicInteractionUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestDynamicDetailInteractionsShowLoginAndStayOnPage() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let entry = app.buttons["discover-dynamic-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()

        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'dynamic-card-'"))
            .firstMatch
        let feedError = app.descendants(matching: .any)["dynamic-feed-error"]
        let feedEmpty = app.descendants(matching: .any)["dynamic-feed-empty"]
        let feedDeadline = Date().addingTimeInterval(25)
        while !card.exists && !feedError.exists && !feedEmpty.exists && Date() < feedDeadline {
            usleep(200_000)
        }
        guard card.exists else {
            throw XCTSkip("需要网络加载动态流")
        }
        card.tap()

        let detail = app.descendants(matching: .any)["dynamic-detail-screen"]
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "点击动态卡片应进入动态详情")
        let body = app.descendants(matching: .any)["dynamic-detail-body"]
        let title = app.descendants(matching: .any)["dynamic-detail-title"]
        let detailError = app.descendants(matching: .any)["dynamic-detail-error"]
        let detailDeadline = Date().addingTimeInterval(20)
        while !body.exists && !title.exists && !detailError.exists && Date() < detailDeadline {
            usleep(200_000)
        }
        guard body.exists || title.exists else {
            throw XCTSkip("需要网络加载动态详情")
        }

        let like = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier MATCHES 'dynamic-detail-[0-9]+-like'"))
            .firstMatch
        guard like.waitForExistence(timeout: 5) else {
            throw XCTSkip("动态详情缺少互动入口")
        }
        for _ in 0..<6 where !like.isHittable {
            app.swipeUp()
        }
        like.tap()
        let usernameField = app.textFields["login.username"]
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5), "游客点击点赞应弹出登录")
        app.buttons["login.cancel"].tap()
        XCTAssertFalse(usernameField.waitForExistence(timeout: 2), "取消登录后应关闭登录 sheet")
        XCTAssertTrue(detail.exists, "取消登录后应留在动态详情页")

        let guestComments = app.buttons["dynamic-comments-guest-login"]
        guard guestComments.waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载动态评论")
        }
        for _ in 0..<10 where !guestComments.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(guestComments.isHittable, "评论区登录引导应滚动到可见位置")
        guestComments.tap()
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5), "游客点击评论入口应弹出登录")
        app.buttons["login.cancel"].tap()
        XCTAssertFalse(usernameField.waitForExistence(timeout: 2), "取消登录后应关闭登录 sheet")
        XCTAssertTrue(detail.exists, "取消登录后应留在动态详情页")
        XCTAssertTrue(guestComments.exists, "登录引导应保留在评论区")

        let menu = app.buttons["dynamic-detail-menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "动态详情应提供操作菜单")
    }
}
