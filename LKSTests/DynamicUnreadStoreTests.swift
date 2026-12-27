import XCTest
@testable import LKS

@MainActor
final class DynamicUnreadStoreTests: XCTestCase {
    func testGuestNeverRequestsUnreadOrMarkRead() async {
        let api = FakeAPIClient()
        let store = DynamicUnreadStore()

        await store.refresh(api: api, isLoggedIn: false)
        await store.markOpened(api: api, isLoggedIn: false, tab: .mixed, firstItem: makeDynamic(1))

        XCTAssertEqual(api.dynamicUnreadCallCount, 0)
        XCTAssertTrue(api.markDynamicReadCalls.isEmpty)
        XCTAssertFalse(store.hasUnread)
    }

    func testLoggedInRefreshSetsAndClearsRedDot() async {
        let api = FakeAPIClient()
        let store = DynamicUnreadStore()
        api.dynamicUnreadResponses = [
            .success(DynamicUnread(allUnread: 4, followUnread: 1, newsUnread: 0, storageReady: true)),
            .success(.zero)
        ]

        await store.refresh(api: api, isLoggedIn: true)

        XCTAssertEqual(api.dynamicUnreadCallCount, 1)
        XCTAssertTrue(store.hasUnread)
        XCTAssertEqual(store.unread.allUnread, 4)

        await store.refresh(api: api, isLoggedIn: true)

        XCTAssertEqual(api.dynamicUnreadCallCount, 2)
        XCTAssertFalse(store.hasUnread)
        XCTAssertEqual(store.unread, .zero)
    }

    func testMarkOpenedCallsMarkReadWithFirstItemAndClearsRedDot() async {
        let api = FakeAPIClient()
        let store = DynamicUnreadStore()
        api.dynamicUnreadResponses = [.success(DynamicUnread(allUnread: 2))]
        await store.refresh(api: api, isLoggedIn: true)
        XCTAssertTrue(store.hasUnread)

        let first = DynamicItem(
            id: 901,
            author: makeAuthor(),
            content: "第一条",
            feedTimeText: "2026-12-27 10:00:00"
        )
        await store.markOpened(api: api, isLoggedIn: true, tab: .mixed, firstItem: first)

        XCTAssertFalse(store.hasUnread)
        XCTAssertEqual(
            api.markDynamicReadCalls,
            [FakeAPIClient.MarkDynamicReadCall(
                tab: .mixed,
                lastReadDynamicID: 901,
                lastReadFeedTime: "2026-12-27 10:00:00"
            )]
        )
    }

    func testFailedUnreadRefreshKeepsPreviousState() async {
        let api = FakeAPIClient()
        let store = DynamicUnreadStore()
        api.dynamicUnreadResponses = [
            .success(DynamicUnread(allUnread: 1)),
            .failure(APIError.network("offline"))
        ]

        await store.refresh(api: api, isLoggedIn: true)
        await store.refresh(api: api, isLoggedIn: true)

        XCTAssertTrue(store.hasUnread)
        XCTAssertEqual(store.unread.allUnread, 1)
    }

    func testResetClearsLocalUnreadState() async {
        let api = FakeAPIClient()
        let store = DynamicUnreadStore()
        api.dynamicUnreadResponses = [.success(DynamicUnread(allUnread: 7))]
        await store.refresh(api: api, isLoggedIn: true)
        XCTAssertTrue(store.hasUnread)

        store.reset()

        XCTAssertFalse(store.hasUnread)
        XCTAssertEqual(store.unread, .zero)
    }
}
