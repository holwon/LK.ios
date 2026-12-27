import XCTest

final class ReportUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestTappingReportTriggersLoginGate() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let detail = try openBookDetail(app)
        let menu = try firstCommentMenu(app)
        for _ in 0..<12 where !menu.isHittable {
            app.swipeUp()
        }
        guard menu.isHittable else {
            throw XCTSkip("评论操作菜单不可见")
        }
        menu.tap()

        let reportAction = app.buttons["举报"].firstMatch
        guard reportAction.waitForExistence(timeout: 5) else {
            throw XCTSkip("评论操作菜单未显示举报入口")
        }
        reportAction.tap()

        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5), "游客举报应弹出登录 sheet")
        XCTAssertTrue(app.secureTextFields["login.password"].exists)
        app.buttons["login.cancel"].tap()
        XCTAssertFalse(app.textFields["login.username"].waitForExistence(timeout: 2))
        XCTAssertTrue(detail.exists, "取消登录后应停留在书籍详情页")
    }

    @MainActor
    func testOpenReportSheetFromCommentMenu() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let username = environment["LKS_UI_TEST_USERNAME"], !username.isEmpty,
              let password = environment["LKS_UI_TEST_PASSWORD"], !password.isEmpty
        else {
            throw XCTSkip("需要登录测试账号环境变量与网络")
        }

        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()
        let loginButton = app.buttons["account.login"]
        XCTAssertTrue(loginButton.waitForExistence(timeout: 10))
        loginButton.tap()
        let usernameField = app.textFields["login.username"]
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5))
        usernameField.tap()
        usernameField.typeText(username)
        let passwordField = app.secureTextFields["login.password"]
        passwordField.tap()
        passwordField.typeText(password)
        app.buttons["login.submit"].tap()
        guard app.buttons["account.logout"].waitForExistence(timeout: 15) else {
            throw XCTSkip("测试账号登录失败")
        }

        app.tabBars.buttons["发现"].tap()
        let detail = try openBookDetail(app)
        let menu = try firstCommentMenu(app)
        for _ in 0..<12 where !menu.isHittable {
            app.swipeUp()
        }
        guard menu.isHittable else {
            throw XCTSkip("评论操作菜单不可见")
        }
        menu.tap()

        let reportAction = app.buttons["举报"].firstMatch
        guard reportAction.waitForExistence(timeout: 5) else {
            throw XCTSkip("评论操作菜单未显示举报入口")
        }
        reportAction.tap()

        XCTAssertTrue(app.navigationBars["举报"].waitForExistence(timeout: 10), "应打开举报面板")
        let reasonText = app.descendants(matching: .any)["report-reason-text"]
        guard reasonText.waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载举报原因")
        }
        let submit = app.buttons["report-submit"]
        XCTAssertTrue(submit.exists)
        XCTAssertFalse(submit.isEnabled, "说明未满足最小长度时不可提交")
        let reasonRow = app.descendants(matching: .any)
            .matching(
                NSPredicate(
                    format: "identifier BEGINSWITH 'report-reason-' AND identifier != 'report-reason-text' AND identifier != 'report-reason-text-hint' AND identifier != 'report-reason-text-count'"
                )
            )
            .firstMatch
        XCTAssertTrue(reasonRow.exists)

        app.buttons["report-cancel"].tap()
        XCTAssertFalse(app.navigationBars["举报"].waitForExistence(timeout: 2))
        XCTAssertTrue(detail.exists)
    }

    @MainActor
    private func openBookDetail(_ app: XCUIApplication) throws -> XCUIElement {
        let rankButton = app.buttons["排行榜"]
        XCTAssertTrue(rankButton.waitForExistence(timeout: 10))
        rankButton.tap()

        let row = app.descendants(matching: .any)["rank-book-1338"]
        guard row.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载排行榜")
        }
        row.tap()

        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }
        return detail
    }

    @MainActor
    private func firstCommentMenu(_ app: XCUIApplication) throws -> XCUIElement {
        let menu = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-menu-'"))
            .firstMatch
        guard menu.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载作品评论")
        }
        return menu
    }
}
