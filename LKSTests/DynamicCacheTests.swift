import XCTest
@testable import LKS

@MainActor
final class DynamicCacheTests: XCTestCase {
    func testFeedCacheExpiresAfterFiveMinutesAndKeysByTab() async {
        let cache = CommunityCache()
        let start = Date(timeIntervalSince1970: 10_000)
        let page = DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: true, nextCursor: "c1")

        await cache.storeDynamicFeed(page, for: .mixed, cursor: nil, page: 1, pageSize: 20, now: start)

        let hit = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20, now: start.addingTimeInterval(5 * 60 - 1))
        let expired = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20, now: start.addingTimeInterval(5 * 60 + 1))
        let otherTab = await cache.dynamicFeed(for: .follow, cursor: nil, page: 1, pageSize: 20, now: start)
        let otherPage = await cache.dynamicFeed(for: .mixed, cursor: "c1", page: 2, pageSize: 20, now: start)

        XCTAssertEqual(hit, page)
        XCTAssertNil(expired)
        XCTAssertNil(otherTab)
        XCTAssertNil(otherPage)
    }

    func testDetailCacheExpiresAfterThirtyMinutes() async {
        let cache = CommunityCache()
        let start = Date(timeIntervalSince1970: 20_000)
        let item = makeDynamic(5)

        await cache.storeDynamicDetail(item, now: start)

        let hit = await cache.dynamicDetail(for: 5, now: start.addingTimeInterval(30 * 60 - 1))
        let expired = await cache.dynamicDetail(for: 5, now: start.addingTimeInterval(30 * 60 + 1))
        let otherID = await cache.dynamicDetail(for: 6, now: start)

        XCTAssertEqual(hit, item)
        XCTAssertNil(expired)
        XCTAssertNil(otherID)
    }

    func testClearRemovesDynamicCaches() async {
        let cache = CommunityCache()
        let now = Date(timeIntervalSince1970: 30_000)
        let page = DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: false)
        await cache.storeDynamicFeed(page, for: .mixed, cursor: nil, page: 1, pageSize: 20, now: now)
        await cache.storeDynamicDetail(makeDynamic(1), now: now)

        await cache.clear()

        let feed = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20, now: now)
        let detail = await cache.dynamicDetail(for: 1, now: now)
        XCTAssertNil(feed)
        XCTAssertNil(detail)
    }

    private func makeDynamic(_ id: Int) -> DynamicItem {
        DynamicItem(id: id, author: makeAuthor(), content: "动态 \(id)")
    }
}
