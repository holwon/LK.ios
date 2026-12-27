import XCTest

final class AccountLibraryUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGuestOpensAndClosesLoginSheet() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()

        let loginButton = app.buttons["account.login"]
        XCTAssertTrue(loginButton.waitForExistence(timeout: 10))
        loginButton.tap()

        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.secureTextFields["login.password"].exists)
        XCTAssertFalse(app.buttons["login.submit"].isEnabled)

        app.buttons["login.cancel"].tap()

        XCTAssertFalse(app.textFields["login.username"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["account.login"].exists)
    }

    @MainActor
    func testGuestOpensAboutAndReturns() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()

        let about = app.buttons["account.about"]
        XCTAssertTrue(about.waitForExistence(timeout: 10))
        about.tap()

        XCTAssertTrue(app.navigationBars["关于 LKS"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["about.version"].waitForExistence(timeout: 5))

        app.navigationBars["关于 LKS"].buttons.element(boundBy: 0).tap()

        XCTAssertTrue(app.buttons["account.about"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testGuestSeesCacheManagementEntry() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["我的"].tap()

        let cache = app.buttons["account.cache"]
        XCTAssertTrue(cache.waitForExistence(timeout: 10))
        cache.tap()

        XCTAssertTrue(app.navigationBars["缓存管理"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["章节数"].exists)
        XCTAssertTrue(app.staticTexts["合计占用"].exists)
    }

    @MainActor
    func testShelfLayoutFilterAndRemoveFlow() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'discover-book-'"))
            .firstMatch
        guard card.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载发现页书籍")
        }
        card.tap()

        let detail = app.descendants(matching: .any)["book-detail-screen"]
        guard detail.waitForExistence(timeout: 20) else {
            throw XCTSkip("需要网络加载书籍详情")
        }

        let shelfButton = app.buttons["book-detail-shelf"]
        XCTAssertTrue(shelfButton.waitForExistence(timeout: 10))
        shelfButton.tap()
        expectation(for: NSPredicate(format: "label == %@", "移出书架"), evaluatedWith: shelfButton)
        waitForExpectations(timeout: 10)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["书架"].tap()

        let book = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'library-book-'"))
            .firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 10))
        let bookIdentifier = book.identifier

        let toList = app.buttons["切换为列表"]
        XCTAssertTrue(toList.waitForExistence(timeout: 5))
        toList.tap()
        XCTAssertTrue(app.buttons["切换为网格"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)[bookIdentifier].waitForExistence(timeout: 5))

        app.buttons["library.filter.已读"].tap()
        XCTAssertTrue(app.staticTexts["没有符合条件的书"].waitForExistence(timeout: 5))
        app.buttons["library.filter.全部"].tap()

        let listedBook = app.descendants(matching: .any)[bookIdentifier]
        XCTAssertTrue(listedBook.waitForExistence(timeout: 5))
        listedBook.press(forDuration: 1.5)

        let remove = app.buttons["移出书架"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()

        XCTAssertTrue(app.staticTexts["书架还是空的"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testLibraryShowsGuestShelfAndHistoryEmptyStates() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()

        app.tabBars.buttons["书架"].tap()

        XCTAssertTrue(app.staticTexts["书架还是空的"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["library.login"].exists)

        app.buttons["library-segment-history"].tap()

        XCTAssertTrue(app.staticTexts["还没有阅读记录"].waitForExistence(timeout: 5))
    }
}
