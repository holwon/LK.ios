import XCTest

final class BookCommentsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestSeesRatingAndCommentsOnBookDetail() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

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

        let rating = app.descendants(matching: .any)["book-rating-summary"]
        guard rating.waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载评分汇总")
        }
        XCTAssertFalse(rating.label.isEmpty)

        let comments = app.descendants(matching: .any)["book-comments-section"]
        guard comments.waitForExistence(timeout: 15) else {
            throw XCTSkip("需要网络加载评论区")
        }

        let hotSort = app.buttons["comments-sort-hot"]
        let latestSort = app.buttons["comments-sort-latest"]
        let guestPrompt = app.descendants(matching: .any)["comments-guest-login-prompt"]
        for _ in 0..<12 where !guestPrompt.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(hotSort.waitForExistence(timeout: 10))
        XCTAssertTrue(latestSort.exists)
        XCTAssertTrue(guestPrompt.waitForExistence(timeout: 10), "游客应看到登录引导")
        XCTAssertTrue(guestPrompt.isHittable, "评论区应滚动到可见位置")

        let firstComment = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'comment-row-'"))
            .firstMatch
        guard firstComment.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载作品评论")
        }

        latestSort.tap()
        XCTAssertTrue(firstComment.waitForExistence(timeout: 20))
    }
}
