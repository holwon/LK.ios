import XCTest

final class SignInWelfareUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testClaimableSignInClaimsAndUpdatesBalance() throws {
        let app = launchFixture("claimable")

        let status = app.staticTexts["sign-in.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(status.label, "可签到")
        XCTAssertEqual(app.staticTexts["sign-in.progress"].label, "1 / 7")

        let day1 = app.descendants(matching: .any)["sign-in.day.1"]
        let day7 = app.descendants(matching: .any)["sign-in.day.7"]
        XCTAssertTrue(day1.exists)
        XCTAssertTrue(day7.exists)
        XCTAssertEqual(day1.label, "第 1 天，138 轻币，可领取")
        XCTAssertEqual(day7.label, "第 7 天，220 轻币，未到")

        let submit = app.buttons["sign-in.submit"]
        XCTAssertTrue(submit.exists)
        XCTAssertTrue(submit.isEnabled)
        XCTAssertEqual(submit.label, "立即签到")

        assertCompactLayout(app: app, submit: submit, day7: day7)
        attachScreenshot(app, name: "state-claimable")

        submit.tap()
        waitForLabel(status, "今日已签到")

        let success = app.staticTexts["sign-in.success"]
        XCTAssertTrue(success.waitForExistence(timeout: 5))
        XCTAssertEqual(success.label, "签到成功，获得 138 轻币")
        XCTAssertEqual(app.staticTexts["sign-in.balance"].label, "轻币余额 551")
        XCTAssertEqual(app.staticTexts["sign-in.progress"].label, "1 / 7")
        XCTAssertEqual(day1.label, "第 1 天，138 轻币，已领取")
        XCTAssertFalse(submit.isEnabled)
        XCTAssertEqual(submit.label, "今日已签到")
        attachScreenshot(app, name: "state-claimed-success")
    }

    @MainActor
    func testClaimFailureShowsErrorAndAllowsRetry() throws {
        let app = launchFixture("claim-failure")

        let status = app.staticTexts["sign-in.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        let submit = app.buttons["sign-in.submit"]
        XCTAssertTrue(submit.isEnabled)
        submit.tap()

        let error = app.staticTexts["sign-in.error"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertEqual(error.label, "签到失败，请稍后重试")
        XCTAssertEqual(status.label, "可签到")
        XCTAssertTrue(submit.isEnabled)
        XCTAssertTrue(app.descendants(matching: .any)["sign-in.day.1"].exists)
        attachScreenshot(app, name: "state-claim-error")
    }

    @MainActor
    func testDuplicateClaimTreatedAsSigned() throws {
        let app = launchFixture("duplicate")

        let status = app.staticTexts["sign-in.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        app.buttons["sign-in.submit"].tap()
        waitForLabel(status, "今日已签到")

        let success = app.staticTexts["sign-in.success"]
        XCTAssertTrue(success.waitForExistence(timeout: 5))
        XCTAssertEqual(success.label, "今日已签到")
        XCTAssertFalse(app.staticTexts["sign-in.error"].exists)
        let submit = app.buttons["sign-in.submit"]
        XCTAssertFalse(submit.isEnabled)
        XCTAssertEqual(submit.label, "今日已签到")
        XCTAssertEqual(app.descendants(matching: .any)["sign-in.day.1"].label, "第 1 天，138 轻币，已领取")
        attachScreenshot(app, name: "state-duplicate-success")
    }

    @MainActor
    func testSubmittingStateDisablesButton() throws {
        let app = launchFixture("submitting")

        let status = app.staticTexts["sign-in.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        let submit = app.buttons["sign-in.submit"]
        submit.tap()

        waitForLabel(submit, "签到中…", timeout: 3)
        XCTAssertFalse(submit.isEnabled)
        attachScreenshot(app, name: "state-submitting")
        waitForLabel(status, "今日已签到", timeout: 8)
        XCTAssertTrue(app.staticTexts["sign-in.success"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["sign-in.balance"].label, "轻币余额 551")
    }

    @MainActor
    func testDay4ProgressHighlightsCurrentDay() throws {
        let app = launchFixture("day4")

        let status = app.staticTexts["sign-in.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(status.label, "今日已签到")
        XCTAssertEqual(app.staticTexts["sign-in.progress"].label, "4 / 7")
        XCTAssertTrue(app.staticTexts["明日第 5 天可领 120 轻币"].exists)

        let amounts = [138, 154, 105, 100, 120, 150, 220]
        for (index, amount) in amounts.enumerated() {
            let day = index + 1
            let cell = app.descendants(matching: .any)["sign-in.day.\(day)"]
            XCTAssertTrue(cell.exists, "缺少第 \(day) 天奖励")
            XCTAssertEqual(cell.label, "第 \(day) 天，\(amount) 轻币，\(day <= 4 ? "已领取" : "未到")")
        }

        let submit = app.buttons["sign-in.submit"]
        XCTAssertFalse(submit.isEnabled)
        XCTAssertEqual(submit.label, "今日已签到")
        attachScreenshot(app, name: "state-day4")
    }

    @MainActor
    func testDay7CompletedStateShowsAllClaimed() throws {
        let app = launchFixture("day7")

        let status = app.staticTexts["sign-in.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(status.label, "今日已签到")
        XCTAssertEqual(app.staticTexts["sign-in.progress"].label, "7 / 7")
        XCTAssertTrue(app.staticTexts["本轮 7 天已完成，明日开启新一轮"].exists)

        let amounts = [138, 154, 105, 100, 120, 150, 220]
        for (index, amount) in amounts.enumerated() {
            let day = index + 1
            let cell = app.descendants(matching: .any)["sign-in.day.\(day)"]
            XCTAssertTrue(cell.exists, "缺少第 \(day) 天奖励")
            XCTAssertEqual(cell.label, "第 \(day) 天，\(amount) 轻币，已领取")
        }

        let submit = app.buttons["sign-in.submit"]
        XCTAssertFalse(submit.isEnabled)
        XCTAssertEqual(submit.label, "今日已签到")
        attachScreenshot(app, name: "state-day7")
    }

    @MainActor
    func testLockedStateDisablesSubmit() throws {
        let app = launchFixture("locked")

        let status = app.staticTexts["sign-in.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(status.label, "未到签到时间")
        XCTAssertEqual(app.staticTexts["sign-in.progress"].label, "0 / 7")
        XCTAssertEqual(
            app.descendants(matching: .any)["sign-in.day.1"].label,
            "第 1 天，138 轻币，未到"
        )
        let submit = app.buttons["sign-in.submit"]
        XCTAssertFalse(submit.isEnabled)
        XCTAssertEqual(submit.label, "未开启")
        attachScreenshot(app, name: "state-locked")
    }

    @MainActor
    func testLoadFailureShowsRetry() throws {
        let app = launchFixture("failed")

        let errorState = app.descendants(matching: .any)["sign-in.error-state"]
        XCTAssertTrue(errorState.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["签到状态加载失败"].exists)
        XCTAssertTrue(app.staticTexts["网络连接失败，请检查网络后重试"].exists)
        let retry = app.buttons["sign-in.retry"]
        XCTAssertTrue(retry.exists)
        XCTAssertTrue(retry.isHittable)
        XCTAssertGreaterThanOrEqual(retry.frame.height, 44)
        attachScreenshot(app, name: "state-load-failed")
        retry.tap()
        XCTAssertTrue(errorState.waitForExistence(timeout: 5))
    }

    @MainActor
    func testLoadingStateShowsSkeleton() throws {
        let app = launchFixture("loading")

        let loading = app.descendants(matching: .any)["sign-in.loading"]
        XCTAssertTrue(loading.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["sign-in.status"].exists)
        attachScreenshot(app, name: "state-loading")
    }

    @MainActor
    func testGuestSignInWelfareOpensLogin() throws {
        let app = launchFixture(nil)

        let guest = app.descendants(matching: .any)["sign-in.guest"]
        XCTAssertTrue(guest.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["登录后查看签到福利"].exists)
        let login = app.buttons["sign-in.login"]
        XCTAssertTrue(login.exists)
        XCTAssertGreaterThanOrEqual(login.frame.height, 44)
        attachScreenshot(app, name: "state-guest")
        login.tap()

        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.secureTextFields["login.password"].exists)
        app.buttons["login.cancel"].tap()
        XCTAssertTrue(guest.waitForExistence(timeout: 5))
    }

    @MainActor
    func testRulesToggleExpandsAndCollapses() throws {
        let app = launchFixture("claimed")
        XCTAssertTrue(app.staticTexts["sign-in.status"].waitForExistence(timeout: 10))

        let toggle = app.buttons["sign-in.rules-toggle"]
        XCTAssertTrue(toggle.exists)
        XCTAssertGreaterThanOrEqual(toggle.frame.height, 44)
        toggle.tap()

        let rule = app.staticTexts["每日可签到 1 次，领取当日轻币奖励。"]
        XCTAssertTrue(rule.waitForExistence(timeout: 5))
        attachScreenshot(app, name: "state-rules-expanded")
        toggle.tap()
        XCTAssertFalse(rule.waitForExistence(timeout: 1))
    }

    @MainActor
    func testAllSevenRewardsFitAndSubmitAboveTabBar() throws {
        let app = launchFixture("claimed")
        XCTAssertTrue(app.staticTexts["sign-in.status"].waitForExistence(timeout: 10))

        let amounts = [138, 154, 105, 100, 120, 150, 220]
        let window = app.windows.firstMatch.frame
        for (index, amount) in amounts.enumerated() {
            let day = index + 1
            let cell = app.descendants(matching: .any)["sign-in.day.\(day)"]
            XCTAssertTrue(cell.exists, "缺少第 \(day) 天奖励")
            XCTAssertEqual(cell.label, "第 \(day) 天，\(amount) 轻币，\(day == 1 ? "已领取" : "未到")")
            XCTAssertGreaterThanOrEqual(cell.frame.minX, window.minX - 1)
            XCTAssertLessThanOrEqual(cell.frame.maxX, window.maxX + 1)
            XCTAssertGreaterThanOrEqual(cell.frame.width, 60)
        }

        let submit = app.buttons["sign-in.submit"]
        XCTAssertTrue(submit.exists)
        XCTAssertTrue(submit.isHittable)
        XCTAssertGreaterThanOrEqual(submit.frame.height, 44)
        XCTAssertFalse(submit.isEnabled)
        XCTAssertEqual(submit.label, "今日已签到")
        assertCompactLayout(app: app, submit: submit, day7: app.descendants(matching: .any)["sign-in.day.7"])
        attachScreenshot(app, name: "state-claimed")
    }

    @MainActor
    private func attachScreenshot(_ app: XCUIApplication, name: String) {
        guard ProcessInfo.processInfo.environment["LKS_UI_TEST_ATTACH_SCREENSHOT"] == "1" else {
            return
        }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func launchFixture(_ fixture: String?) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing", "-ui-testing-open-signin"]
        if let fixture {
            app.launchArguments += ["-signin-fixture", fixture]
        }
        app.launch()
        XCTAssertTrue(app.navigationBars["签到福利"].waitForExistence(timeout: 10))
        return app
    }

    @MainActor
    private func waitForLabel(_ element: XCUIElement, _ label: String, timeout: TimeInterval = 8) {
        expectation(for: NSPredicate(format: "label == %@", label), evaluatedWith: element)
        waitForExpectations(timeout: timeout)
    }

    @MainActor
    private func assertCompactLayout(app: XCUIApplication, submit: XCUIElement, day7: XCUIElement) {
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(day7.frame.minX, window.minX - 1)
        XCTAssertLessThanOrEqual(day7.frame.maxX, window.maxX + 1)
        XCTAssertGreaterThanOrEqual(day7.frame.width, 60)
        XCTAssertTrue(submit.isHittable)
        XCTAssertGreaterThanOrEqual(submit.frame.height, 44)
        let tabBar = app.tabBars.firstMatch
        if tabBar.exists, tabBar.frame.height > 0 {
            XCTAssertLessThanOrEqual(submit.frame.maxY, tabBar.frame.minY + 1)
        }
    }
}
