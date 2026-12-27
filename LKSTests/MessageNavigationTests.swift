import XCTest
@testable import LKS

@MainActor
final class MessageNavigationTests: XCTestCase {
    func testBookCommentsFocusPassesCommentIDAndInsertsRootComment() async {
        let api = FakeAPIClient()
        let root = Comment(
            id: 77,
            rootCommentID: 0,
            author: makeAuthor(uid: 7, nickname: "根评论作者"),
            content: "被回复的根评论"
        )
        api.bookCommentsResponses = [
            .success(CommentPage(
                items: [],
                page: 1,
                hasMore: false,
                total: 0,
                rootComment: root
            ))
        ]
        let viewModel = BookCommentsViewModel(bookID: 1338, focusCommentID: 77)

        await viewModel.loadIfNeeded(api: api, cache: CommunityCache())

        XCTAssertEqual(api.bookCommentsCalls.first?.bookID, 1338)
        XCTAssertEqual(api.bookCommentsCalls.first?.commentID, 77)
        XCTAssertEqual(viewModel.items.map(\.id), [77])
        XCTAssertEqual(viewModel.scrollTargetCommentID, 77)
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
