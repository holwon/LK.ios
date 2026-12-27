import XCTest
@testable import LKS

@MainActor
final class MessageNavigationTests: XCTestCase {
    func testBookCommentsFocusLocatesRootThroughDedicatedLookupAndKeepsListUnscoped() async {
        let api = FakeAPIClient()
        let root = Comment(
            id: 77,
            rootCommentID: 0,
            author: makeAuthor(uid: 7, nickname: "根评论作者"),
            content: "被回复的根评论"
        )
        let first = Comment(
            id: 1,
            rootCommentID: 0,
            author: makeAuthor(uid: 8, nickname: "普通评论"),
            content: "列表第一条"
        )
        let second = Comment(
            id: 2,
            rootCommentID: 0,
            author: makeAuthor(uid: 9, nickname: "普通评论二"),
            content: "下一页"
        )
        let latestOnly = Comment(
            id: 3,
            rootCommentID: 0,
            author: makeAuthor(uid: 10, nickname: "最新"),
            content: "最新评论"
        )
        api.bookCommentsResponses = [
            .success(CommentPage(items: [first], page: 1, hasMore: true, total: 3)),
            .success(CommentPage(items: [], page: 1, hasMore: false, total: 0, rootComment: root)),
            .success(CommentPage(items: [second], page: 2, hasMore: false, total: 3)),
            .success(CommentPage(items: [root, latestOnly], page: 1, hasMore: false, total: 2)),
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338, focusCommentID: 77)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(api.bookCommentsCalls.map(\.commentID), [0, 77])
        XCTAssertEqual(api.bookCommentsCalls.first?.bookID, 1338)
        XCTAssertEqual(api.bookCommentsCalls.first?.page, 1)
        XCTAssertEqual(api.bookCommentsCalls.first?.pageSize, 20)
        XCTAssertEqual(api.bookCommentsCalls.last?.bookID, 1338)
        XCTAssertEqual(viewModel.items.map(\.id), [77, 1])
        XCTAssertEqual(viewModel.scrollTargetCommentID, 77)

        await viewModel.loadMore(api: api, cache: cache)
        XCTAssertEqual(api.bookCommentsCalls.last?.commentID, 0)
        XCTAssertEqual(api.bookCommentsCalls.last?.page, 2)
        XCTAssertEqual(viewModel.items.map(\.id), [77, 1, 2])

        await viewModel.selectSort(.latest, api: api, cache: cache)
        XCTAssertEqual(api.bookCommentsCalls.last?.commentID, 0)
        XCTAssertEqual(api.bookCommentsCalls.last?.sort, .latest)
        XCTAssertEqual(viewModel.items.map(\.id), [77, 3])
        XCTAssertEqual(viewModel.scrollTargetCommentID, 77)

        await viewModel.refresh(api: api, cache: cache)
        XCTAssertEqual(api.bookCommentsCalls.last?.commentID, 0)
        XCTAssertEqual(api.bookCommentsCalls.last?.page, 1)
        XCTAssertEqual(api.bookCommentsCalls.last?.sort, .latest)
        XCTAssertEqual(viewModel.items.map(\.id), [77])
        XCTAssertEqual(viewModel.scrollTargetCommentID, 77)
        XCTAssertEqual(api.bookCommentsCalls.filter { $0.commentID == 77 }.count, 1)
    }

    func testRatingFocusLoadsRatingScopeAndLocatesRootComment() async {
        let api = FakeAPIClient()
        let root = Comment(
            id: 77,
            rootCommentID: 0,
            author: makeAuthor(uid: 7, nickname: "评分作者"),
            content: "被定位的评分",
            ratingStars: 4,
            commentType: .rating
        )
        let other = Comment(
            id: 1,
            rootCommentID: 0,
            author: makeAuthor(uid: 8, nickname: "其他评分"),
            content: "另一条评分",
            ratingStars: 5,
            commentType: .rating
        )
        api.bookCommentsResponses = [
            .success(CommentPage(items: [other], page: 1, hasMore: false, total: 1)),
            .success(CommentPage(items: [], page: 1, hasMore: false, total: 0, rootComment: root))
        ]
        let viewModel = RatingViewModel(bookID: 1338, focusCommentID: 77)

        await viewModel.loadIfNeeded(api: api, cache: CommunityCache())

        XCTAssertEqual(api.bookCommentsCalls.map(\.scope), [.rating, .rating])
        XCTAssertEqual(api.bookCommentsCalls.map(\.commentID), [0, 77])
        XCTAssertEqual(viewModel.items.map(\.id), [77, 1])
        XCTAssertEqual(viewModel.comments.scrollTargetCommentID, 77)
    }

    func testBookCommentsWithoutFocusKeepsZeroCommentID() async {
        let api = FakeAPIClient()
        api.bookCommentsResponses = [
            .success(CommentPage(items: [], page: 1, hasMore: false, total: 0))
        ]
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.loadIfNeeded(api: api, cache: CommunityCache())

        XCTAssertEqual(api.bookCommentsCalls.first?.commentID, 0)
        XCTAssertNil(viewModel.scrollTargetCommentID)
    }

    func testReaderViewModelBuildsParagraphTargetForDeepLink() async {
        let api = FakeAPIClient()
        let blocks: [ReaderBlock] = [
            .paragraph(ParagraphBlock(
                number: 1,
                text: "第一段",
                indentEm: 0,
                spacingBefore: 0,
                spacingAfter: 0,
                anchorRange: 0..<3,
                paragraphHash: "hash-1",
                commentCount: 1
            ))
        ]
        let document = ChapterDocument(
            id: 324572,
            bookID: 1338,
            volumeID: 9,
            title: "第一章",
            chapterNo: 1,
            bodyVersion: 3,
            selectionBodyVersion: 7,
            blocks: blocks,
            anchor: nil,
            anchorQuality: .none
        )
        api.chapterDetailResponses = [
            .success(ChapterDetail(
                id: 324572,
                bookID: 1338,
                volumeID: 9,
                title: "第一章",
                chapterNo: 1,
                access: .publicAccess,
                wordCount: 3,
                body: ChapterBody(
                    bodyVersion: 3,
                    charCount: 3,
                    bodyText: "第一段",
                    bodyHTML: "<p>第一段</p>",
                    readingAnchor: nil,
                    paragraphs: []
                ),
                previousChapterID: nil,
                nextChapterID: nil
            ))
        ]
        api.chapterParagraphsResponses = [.success(document)]
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1338, bookTitle: "测试书", chapterID: 324572))

        await viewModel.load(api: api)
        var deepLink = ReaderDeepLinkState(paragraphNo: 1)
        let paragraphNo = deepLink.consumeParagraphNo()
        let target = paragraphNo.flatMap { viewModel.paragraphCommentTarget(for: $0) }

        XCTAssertEqual(target?.locator.bookID, 1338)
        XCTAssertEqual(target?.locator.chapterID, 324572)
        XCTAssertEqual(target?.locator.paragraphNo, 1)
        XCTAssertEqual(target?.locator.paragraphHash, "hash-1")
    }
}
