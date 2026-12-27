import XCTest

final class CommunityAcceptanceUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestBookDetailRatingCommentsSortAndAuthorProfile() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let detail = try openRankBook(app, identifier: "rank-book-1338")

        let rating = app.descendants(matching: .any)["book-rating-summary"]
        guard rating.waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载评分汇总")
        }
        XCTAssertFalse(rating.label.isEmpty)

        let latestSort = app.buttons["comments-sort-latest"]
        let hotSort = app.buttons["comments-sort-hot"]
        let guestPrompt = app.descendants(matching: .any)["comments-guest-login-prompt"]
        for _ in 0..<14 where !guestPrompt.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(latestSort.waitForExistence(timeout: 10))
        XCTAssertTrue(hotSort.exists)
        XCTAssertTrue(guestPrompt.exists)
        latestSort.tap()
        hotSort.tap()
        attachScreenshot(app, name: "01-book-detail-comments-light")

        let authorButton = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'comment-row-'")
        ).firstMatch
        guard authorButton.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载作品评论")
        }
        for _ in 0..<12 where !authorButton.isHittable {
            app.swipeUp()
        }
        guard authorButton.isHittable else {
            throw XCTSkip("评论作者不可见")
        }
        authorButton.tap()

        let profile = app.descendants(matching: .any)["user-profile-screen"]
        guard profile.waitForExistence(timeout: 15) else {
            XCTFail("点击评论作者应进入用户主页")
            return
        }
        XCTAssertTrue(app.staticTexts["profile-nickname"].waitForExistence(timeout: 10))
        attachScreenshot(app, name: "02-user-profile-light")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "返回后应回到书籍详情")
    }

    @MainActor
    func testGuestWriteGatesKeepContext() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let detail = try openRankBook(app, identifier: "rank-book-1338")
        let guestPrompt = app.descendants(matching: .any)["comments-guest-login-prompt"]
        for _ in 0..<14 where !guestPrompt.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(guestPrompt.waitForExistence(timeout: 10))
        guestPrompt.tap()
        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5))
        app.buttons["login.cancel"].tap()
        XCTAssertTrue(app.textFields["login.username"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(guestPrompt.exists)
        XCTAssertTrue(detail.exists)

        let likeButton = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'comment-like-'")
        ).firstMatch
        if likeButton.waitForExistence(timeout: 20) {
            for _ in 0..<12 where !likeButton.isHittable {
                app.swipeUp()
            }
            if likeButton.isHittable {
                likeButton.tap()
                XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5))
                app.buttons["login.cancel"].tap()
                XCTAssertTrue(app.textFields["login.username"].waitForNonExistence(timeout: 5))
                XCTAssertTrue(detail.exists)
            }
        }

        let ratingAction = app.buttons["book-rating-action"]
        for _ in 0..<14 where !ratingAction.isHittable {
            app.swipeDown()
        }
        if ratingAction.waitForExistence(timeout: 5) {
            for _ in 0..<14 where !ratingAction.isHittable {
                app.swipeDown()
            }
            if ratingAction.isHittable {
                ratingAction.tap()
                XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5))
                app.buttons["login.cancel"].tap()
                XCTAssertTrue(app.textFields["login.username"].waitForNonExistence(timeout: 5))
                XCTAssertTrue(detail.exists)
            }
        }
    }

    @MainActor
    func testGuestDynamicEntryFeedDetailAuthorAndNestedProfileDestination() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let entry = app.buttons["discover-dynamic-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        XCTAssertEqual(entry.label, "动态", "游客不应看到动态未读红点")
        entry.tap()

        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'dynamic-card-'"))
            .firstMatch
        guard card.waitForExistence(timeout: 25) else {
            throw XCTSkip("需要网络加载动态流")
        }
        attachScreenshot(app, name: "03-dynamic-feed-light")
        card.tap()

        let detail = app.descendants(matching: .any)["dynamic-detail-screen"]
        guard detail.waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载动态详情")
        }
        attachScreenshot(app, name: "04-dynamic-detail-light")

        let commentAuthor = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'comment-row-'")
        ).firstMatch
        if commentAuthor.waitForExistence(timeout: 8) {
            for _ in 0..<12 where !commentAuthor.isHittable {
                app.swipeUp()
            }
            if commentAuthor.isHittable {
                commentAuthor.tap()
                let commentProfile = app.descendants(matching: .any)["user-profile-screen"]
                XCTAssertTrue(commentProfile.waitForExistence(timeout: 15), "点击动态评论作者应进入用户主页")
                app.navigationBars.buttons.element(boundBy: 0).tap()
                XCTAssertTrue(detail.waitForExistence(timeout: 10), "返回后应回到动态详情")
                for _ in 0..<6 {
                    app.swipeDown()
                }
            }
        }

        let authorLink = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'dynamic-detail-' AND identifier ENDSWITH '-author'")
        ).firstMatch
        guard authorLink.waitForExistence(timeout: 10) else {
            throw XCTSkip("动态详情没有作者入口")
        }
        for _ in 0..<8 where !authorLink.isHittable {
            app.swipeDown()
        }
        guard authorLink.isHittable else {
            throw XCTSkip("动态详情作者入口不可见")
        }
        authorLink.tap()

        let profile = app.descendants(matching: .any)["user-profile-screen"]
        guard profile.waitForExistence(timeout: 15) else {
            XCTFail("点击动态作者应进入用户主页")
            return
        }

        let dynamicsSegment = app.buttons["profile-segment-dynamics"]
        if dynamicsSegment.waitForExistence(timeout: 10) {
            dynamicsSegment.tap()
            let summaryCard = app.buttons.matching(
                NSPredicate(format: "identifier BEGINSWITH 'profile-dynamic-detail-'")
            ).firstMatch
            if summaryCard.waitForExistence(timeout: 15) {
                summaryCard.tap()
                XCTAssertTrue(detail.waitForExistence(timeout: 15), "用户主页动态应能进入动态详情")
                app.navigationBars.buttons.element(boundBy: 0).tap()
                XCTAssertTrue(profile.waitForExistence(timeout: 10))
            }
        }

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "返回后应回到动态详情")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(card.waitForExistence(timeout: 10), "返回后应回到动态流")
    }

    @MainActor
    func testGuestReaderVolumeCommentsSheetAndBack() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let detail = try openDiscoverBookReader(app)

        let volumeButton = app.buttons["reader-volume-comments-button"]
        XCTAssertTrue(volumeButton.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(volumeButton.frame.width, 44)
        XCTAssertGreaterThanOrEqual(volumeButton.frame.height, 44)
        volumeButton.tap()

        let sheet = app.descendants(matching: .any)["volume-comments-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        attachScreenshot(app, name: "05-volume-comments-light")
        app.buttons["volume-comments-done"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))

        let close = app.buttons["reader-close-button"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(close.frame.width, 44)
        XCTAssertGreaterThanOrEqual(close.frame.height, 44)
        close.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
    }

    @MainActor
    func testGuestAccountPromptAndDarkModeSmoke() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing", "-AppleInterfaceStyle", "Dark"]
        app.launch()

        let accountTab = app.tabBars.buttons["我的"]
        XCTAssertTrue(accountTab.waitForExistence(timeout: 10))
        accountTab.tap()

        let login = app.buttons["account.login"]
        XCTAssertTrue(login.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["account.messagesLoginPrompt"].exists)
        attachScreenshot(app, name: "06-account-guest-dark")

        app.tabBars.buttons["发现"].tap()
        let entry = app.buttons["discover-dynamic-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()

        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'dynamic-card-'"))
            .firstMatch
        guard card.waitForExistence(timeout: 25) else {
            throw XCTSkip("需要网络加载动态流")
        }
        attachScreenshot(app, name: "07-dynamic-feed-dark")
        card.tap()
        let detail = app.descendants(matching: .any)["dynamic-detail-screen"]
        if detail.waitForExistence(timeout: 15) {
            attachScreenshot(app, name: "08-dynamic-detail-dark")
        }
    }

    @MainActor
    func testAccessibilityTextSizeBookDetailCommentsRemainReachable() throws {
        let app = XCUIApplication()
        app.launchArguments += [
            "-ui-testing",
            "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityL"
        ]
        app.launch()

        let detail = try openRankBook(app, identifier: "rank-book-1338")
        let rating = app.descendants(matching: .any)["book-rating-summary"]
        guard rating.waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载评分汇总")
        }

        let guestPrompt = app.descendants(matching: .any)["comments-guest-login-prompt"]
        for _ in 0..<20 where !guestPrompt.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(guestPrompt.waitForExistence(timeout: 10))
        XCTAssertTrue(guestPrompt.isHittable, "无障碍大字号下评论入口应可达")
        XCTAssertTrue(detail.exists)
        attachScreenshot(app, name: "09-book-detail-accessibility")
    }

    @MainActor
    private func openRankBook(_ app: XCUIApplication, identifier: String) throws -> XCUIElement {
        let rankButton = app.buttons["排行榜"]
        XCTAssertTrue(rankButton.waitForExistence(timeout: 10))
        rankButton.tap()

        let row = app.descendants(matching: .any)[identifier]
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
    private func openDiscoverBookReader(_ app: XCUIApplication) throws -> XCUIElement {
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

    @MainActor
    private func attachScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
