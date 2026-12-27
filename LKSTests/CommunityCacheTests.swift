import XCTest
@testable import LKS

@MainActor
final class CommunityCacheTests: XCTestCase {
    func testCommentPageCacheHitWithinTTLAndMissAfterExpiry() async {
        let cache = CommunityCache()
        let query = CommentQuery(scope: .book, bookID: 1338, page: 1, pageSize: 20, sort: .hot)
        let page = makePage(id: 1)
        let start = Date(timeIntervalSince1970: 1_000)

        await cache.storeCommentPage(page, for: query, now: start)
        let hit = await cache.commentPage(for: query, now: start.addingTimeInterval(60))
        let expired = await cache.commentPage(for: query, now: start.addingTimeInterval(30 * 60 + 1))

        XCTAssertEqual(hit, page)
        XCTAssertNil(expired)
    }

    func testCommentPageCacheKeyIncludesSortPageAndCommentID() async {
        let cache = CommunityCache()
        let hot = CommentQuery(scope: .book, bookID: 1, page: 1, pageSize: 20, sort: .hot)
        let latest = CommentQuery(scope: .book, bookID: 1, page: 1, pageSize: 20, sort: .latest)
        let page2 = CommentQuery(scope: .book, bookID: 1, page: 2, pageSize: 20, sort: .hot)
        let replies = CommentQuery(scope: .book, bookID: 1, commentID: 9, page: 1, pageSize: 20, sort: .hot)
        let now = Date(timeIntervalSince1970: 2_000)

        await cache.storeCommentPage(makePage(id: 1), for: hot, now: now)

        let hotHit = await cache.commentPage(for: hot, now: now)
        let latestMiss = await cache.commentPage(for: latest, now: now)
        let page2Miss = await cache.commentPage(for: page2, now: now)
        let repliesMiss = await cache.commentPage(for: replies, now: now)

        XCTAssertEqual(hotHit?.items.first?.id, 1)
        XCTAssertNil(latestMiss)
        XCTAssertNil(page2Miss)
        XCTAssertNil(repliesMiss)
    }

    func testEmojiCatalogCacheHitAndExpiry() async {
        let cache = CommunityCache()
        let emojis = [
            CommentEmoji(id: 1, code: "[s:1]", url: URL(string: "https://static.example.test/1.gif")!)
        ]
        let start = Date(timeIntervalSince1970: 3_000)

        await cache.storeEmojiCatalog(emojis, now: start)

        let hit = await cache.emojiCatalog(now: start.addingTimeInterval(30 * 60 - 1))
        let expired = await cache.emojiCatalog(now: start.addingTimeInterval(30 * 60 + 1))

        XCTAssertEqual(hit, emojis)
        XCTAssertNil(expired)
    }

    func testInvalidateCommentPagesKeepsEmojiCatalogAndClearRemovesEverything() async {
        let cache = CommunityCache()
        let query = CommentQuery(scope: .book, bookID: 1, page: 1, pageSize: 20, sort: .hot)
        let emojis = [
            CommentEmoji(id: 1, code: "[s:1]", url: URL(string: "https://static.example.test/1.gif")!)
        ]
        let now = Date(timeIntervalSince1970: 4_000)

        await cache.storeCommentPage(makePage(id: 1), for: query, now: now)
        await cache.storeEmojiCatalog(emojis, now: now)

        await cache.invalidateCommentPages()

        let pageAfterInvalidate = await cache.commentPage(for: query, now: now)
        let emojiAfterInvalidate = await cache.emojiCatalog(now: now)
        XCTAssertNil(pageAfterInvalidate)
        XCTAssertEqual(emojiAfterInvalidate, emojis)

        await cache.storeCommentPage(makePage(id: 2), for: query, now: now)
        await cache.clear()

        let pageAfterClear = await cache.commentPage(for: query, now: now)
        let emojiAfterClear = await cache.emojiCatalog(now: now)
        XCTAssertNil(pageAfterClear)
        XCTAssertNil(emojiAfterClear)
    }

    func testParagraphCommentCacheUsesLocatorKeysAndExpiresAfterTTL() async {
        let cache = CommunityCache()
        let locator = ParagraphCommentLocator(
            bookID: 1338,
            chapterID: 324572,
            bodyVersion: 3,
            paragraphNo: 5,
            paragraphHash: "hash-abc"
        )
        let query = ParagraphCommentQuery(locator: locator, page: 1, pageSize: 20)
        let otherParagraph = ParagraphCommentQuery(
            locator: ParagraphCommentLocator(
                bookID: 1338,
                chapterID: 324572,
                bodyVersion: 3,
                paragraphNo: 6,
                paragraphHash: "hash-def"
            ),
            page: 1,
            pageSize: 20
        )
        let replyQuery = ParagraphCommentReplyQuery(locator: locator, commentID: 51, page: 1, pageSize: 50)
        let page = ParagraphCommentPage(items: [], page: 1, hasMore: true, total: 3, commentCount: 3)
        let replyPage = ParagraphCommentPage(items: [], page: 1, hasMore: false, total: 0, commentCount: 0)
        let start = Date(timeIntervalSince1970: 5_000)

        await cache.storeParagraphCommentPage(page, for: query, now: start)
        await cache.storeParagraphCommentReplyPage(replyPage, for: replyQuery, now: start)

        let hit = await cache.paragraphCommentPage(for: query, now: start.addingTimeInterval(60))
        let expired = await cache.paragraphCommentPage(for: query, now: start.addingTimeInterval(30 * 60 + 1))
        let otherMiss = await cache.paragraphCommentPage(for: otherParagraph, now: start)
        let replyHit = await cache.paragraphCommentReplyPage(for: replyQuery, now: start.addingTimeInterval(60))
        let replyExpired = await cache.paragraphCommentReplyPage(
            for: replyQuery,
            now: start.addingTimeInterval(30 * 60 + 1)
        )

        XCTAssertEqual(hit, page)
        XCTAssertNil(expired)
        XCTAssertNil(otherMiss)
        XCTAssertEqual(replyHit, replyPage)
        XCTAssertNil(replyExpired)

        await cache.invalidateParagraphCommentPages()
        let pageAfterInvalidate = await cache.paragraphCommentPage(for: query, now: start)
        let replyAfterInvalidate = await cache.paragraphCommentReplyPage(for: replyQuery, now: start)
        XCTAssertNil(pageAfterInvalidate)
        XCTAssertNil(replyAfterInvalidate)
    }

    func testClearRemovesParagraphCaches() async {
        let cache = CommunityCache()
        let locator = ParagraphCommentLocator(
            bookID: 1,
            chapterID: 2,
            bodyVersion: 3,
            paragraphNo: 4,
            paragraphHash: "hash"
        )
        let query = ParagraphCommentQuery(locator: locator, page: 1, pageSize: 20)
        let page = ParagraphCommentPage(items: [], page: 1, hasMore: false, total: 0, commentCount: 0)
        let now = Date(timeIntervalSince1970: 6_000)

        await cache.storeParagraphCommentPage(page, for: query, now: now)
        await cache.clear()

        let cleared = await cache.paragraphCommentPage(for: query, now: now)
        XCTAssertNil(cleared)
    }

    private func makePage(id: Int) -> CommentPage {
        CommentPage(
            items: [
                Comment(
                    id: id,
                    author: CommentAuthor(
                        uid: 1,
                        nickname: "读者",
                        avatarURL: nil,
                        levelName: "平民",
                        level: 1,
                        medals: [],
                        followed: false,
                        canDM: false,
                        dmDisabledReason: nil
                    ),
                    content: "评论 \(id)"
                )
            ],
            page: 1,
            hasMore: false,
            total: 1
        )
    }
}
