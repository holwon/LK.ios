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
        let commentQuery = DynamicCommentQuery(dynamicID: 1, pageSize: 20)
        await cache.storeDynamicCommentPage(
            DynamicCommentPage(items: [makeDynamicComment(10)], page: 1, hasMore: false),
            for: commentQuery,
            now: now
        )

        await cache.clear()

        let feed = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20, now: now)
        let detail = await cache.dynamicDetail(for: 1, now: now)
        let comments = await cache.dynamicCommentPage(for: commentQuery, now: now)
        XCTAssertNil(feed)
        XCTAssertNil(detail)
        XCTAssertNil(comments)
    }

    func testDynamicCommentCacheExpiresAfterThirtyMinutesAndKeysByQuery() async {
        let cache = CommunityCache()
        let start = Date(timeIntervalSince1970: 40_000)
        let query = DynamicCommentQuery(dynamicID: 501, sort: .latest, pageSize: 20)
        let page = DynamicCommentPage(items: [makeDynamicComment(101)], page: 1, hasMore: true, nextCursor: "c1")

        await cache.storeDynamicCommentPage(page, for: query, now: start)

        let hit = await cache.dynamicCommentPage(for: query, now: start.addingTimeInterval(30 * 60 - 1))
        let expired = await cache.dynamicCommentPage(for: query, now: start.addingTimeInterval(30 * 60 + 1))
        let otherDynamic = await cache.dynamicCommentPage(
            for: DynamicCommentQuery(dynamicID: 502, pageSize: 20),
            now: start
        )
        let otherSort = await cache.dynamicCommentPage(
            for: DynamicCommentQuery(dynamicID: 501, sort: .hot, pageSize: 20),
            now: start
        )
        let replyQuery = DynamicCommentQuery(dynamicID: 501, commentID: 101, pageSize: 20)
        let otherComment = await cache.dynamicCommentPage(for: replyQuery, now: start)
        let otherCursor = await cache.dynamicCommentPage(
            for: DynamicCommentQuery(dynamicID: 501, cursor: "c1", page: 2, pageSize: 20),
            now: start
        )

        XCTAssertEqual(hit, page)
        XCTAssertNil(expired)
        XCTAssertNil(otherDynamic)
        XCTAssertNil(otherSort)
        XCTAssertNil(otherComment)
        XCTAssertNil(otherCursor)
    }

    func testInvalidateDynamicCommentPagesByDynamicIDKeepsOthers() async {
        let cache = CommunityCache()
        let now = Date(timeIntervalSince1970: 50_000)
        let queryA = DynamicCommentQuery(dynamicID: 501, pageSize: 20)
        let queryB = DynamicCommentQuery(dynamicID: 601, pageSize: 20)
        await cache.storeDynamicCommentPage(
            DynamicCommentPage(items: [makeDynamicComment(1)]),
            for: queryA,
            now: now
        )
        await cache.storeDynamicCommentPage(
            DynamicCommentPage(items: [makeDynamicComment(2)]),
            for: queryB,
            now: now
        )

        await cache.invalidateDynamicCommentPages(dynamicID: 501)

        let pageA = await cache.dynamicCommentPage(for: queryA, now: now)
        let pageB = await cache.dynamicCommentPage(for: queryB, now: now)
        XCTAssertNil(pageA)
        XCTAssertNotNil(pageB)

        await cache.invalidateDynamicCommentPages()
        let pageBAfter = await cache.dynamicCommentPage(for: queryB, now: now)
        XCTAssertNil(pageBAfter)
    }

    func testInvalidateDynamicClearsDetailFeedsAndCommentsForIDOnly() async {
        let cache = CommunityCache()
        let now = Date(timeIntervalSince1970: 60_000)
        let commentQueryA = DynamicCommentQuery(dynamicID: 5, pageSize: 20)
        let commentQueryB = DynamicCommentQuery(dynamicID: 6, pageSize: 20)
        await cache.storeDynamicDetail(makeDynamic(5), now: now)
        await cache.storeDynamicDetail(makeDynamic(6), now: now)
        await cache.storeDynamicFeed(
            DynamicPage(items: [makeDynamic(5)], page: 1, hasMore: false),
            for: .mixed,
            cursor: nil,
            page: 1,
            pageSize: 20,
            now: now
        )
        await cache.storeDynamicCommentPage(
            DynamicCommentPage(items: [makeDynamicComment(1)]),
            for: commentQueryA,
            now: now
        )
        await cache.storeDynamicCommentPage(
            DynamicCommentPage(items: [makeDynamicComment(2)]),
            for: commentQueryB,
            now: now
        )

        await cache.invalidateDynamic(dynamicID: 5)

        let detailA = await cache.dynamicDetail(for: 5, now: now)
        let detailB = await cache.dynamicDetail(for: 6, now: now)
        let feed = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20, now: now)
        let commentsA = await cache.dynamicCommentPage(for: commentQueryA, now: now)
        let commentsB = await cache.dynamicCommentPage(for: commentQueryB, now: now)
        XCTAssertNil(detailA)
        XCTAssertNotNil(detailB)
        XCTAssertNil(feed)
        XCTAssertNil(commentsA)
        XCTAssertNotNil(commentsB)
    }

    private func makeDynamic(_ id: Int) -> DynamicItem {
        DynamicItem(id: id, author: makeAuthor(), content: "动态 \(id)")
    }
}
