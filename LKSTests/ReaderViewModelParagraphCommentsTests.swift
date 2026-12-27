import XCTest
@testable import LKS

@MainActor
final class ReaderViewModelParagraphCommentsTests: XCTestCase {
    func testParagraphDescriptorsAndTargetUseDocumentMetadata() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 324572))]
        api.chapterParagraphsResponses = [
            .success(makeDocument(
                blocks: [
                    paragraph(number: 1, text: "第一段", range: 0..<3, hash: "hash-1", count: 2),
                    paragraph(number: 2, text: "第二段", range: 4..<7, hash: "hash-2", count: 0)
                ],
                selectionBodyVersion: 7
            ))
        ]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1338, bookTitle: "测试书", chapterID: 324572))
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.paragraphDescriptors, [
            ReaderParagraphDescriptor(number: 1, anchorRange: 0..<3, commentCount: 2, hasHash: true),
            ReaderParagraphDescriptor(number: 2, anchorRange: 4..<7, commentCount: 0, hasHash: true)
        ])

        let target = viewModel.paragraphCommentTarget(for: 1)
        XCTAssertEqual(
            target,
            ParagraphCommentTarget(
                locator: ParagraphCommentLocator(
                    bookID: 1338,
                    chapterID: 324572,
                    bodyVersion: 7,
                    paragraphNo: 1,
                    paragraphHash: "hash-1"
                ),
                volumeID: 9,
                excerpt: "第一段",
                initialCount: 2
            )
        )
        XCTAssertNil(viewModel.paragraphCommentTarget(for: 3))
    }

    func testParagraphDescriptorsUseSyntheticRangesWithoutAnchor() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 324572))]
        api.chapterParagraphsResponses = [
            .success(makeDocument(
                blocks: [
                    paragraph(number: 1, text: "第一段", range: nil, hash: "hash-1", count: 2),
                    paragraph(number: 2, text: "第二段", range: nil, hash: "hash-2", count: 0)
                ],
                selectionBodyVersion: 7,
                anchor: nil
            ))
        ]
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1338, bookTitle: "测试书", chapterID: 324572))
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.paragraphDescriptors, [
            ReaderParagraphDescriptor(number: 1, anchorRange: 0..<3, commentCount: 2, hasHash: true),
            ReaderParagraphDescriptor(number: 2, anchorRange: 4..<7, commentCount: 0, hasHash: true)
        ])
    }

    func testSetParagraphCommentCountUpdatesDescriptorsWithoutChangingDocumentOrPagination() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 324572))]
        api.chapterParagraphsResponses = [
            .success(makeDocument(
                blocks: [
                    paragraph(number: 1, text: "第一段", range: 0..<3, hash: "hash-1", count: 2),
                    paragraph(number: 2, text: "第二段", range: 4..<7, hash: "hash-2", count: 0)
                ],
                selectionBodyVersion: 7
            ))
        ]
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1338, bookTitle: "测试书", chapterID: 324572))
        await viewModel.load(api: api)
        let documentBefore = viewModel.document
        let pagesBefore = CoreTextPaginator(justifiesLines: true).paginate(
            document: documentBefore!,
            settings: ReaderSettings(),
            size: CGSize(width: 320, height: 480)
        )

        viewModel.setParagraphCommentCount(5, for: 1)
        viewModel.setParagraphCommentCount(0, for: 2)

        XCTAssertEqual(viewModel.paragraphCommentCount(for: 1), 5)
        XCTAssertEqual(viewModel.paragraphCommentCount(for: 2), 0)
        XCTAssertEqual(viewModel.document, documentBefore)
        XCTAssertEqual(viewModel.paragraphDescriptors.map(\.commentCount), [5, 0])

        let pagesAfter = CoreTextPaginator(justifiesLines: true).paginate(
            document: viewModel.document!,
            settings: ReaderSettings(),
            size: CGSize(width: 320, height: 480)
        )
        XCTAssertEqual(pagesAfter, pagesBefore)
    }

    func testUpdateParagraphCommentLocatorUpdatesTargetWithoutChangingDocument() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 324572))]
        api.chapterParagraphsResponses = [
            .success(makeDocument(
                blocks: [
                    paragraph(number: 1, text: "第一段", range: 0..<3, hash: "hash-1", count: 2)
                ],
                selectionBodyVersion: 7
            ))
        ]
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1338, bookTitle: "测试书", chapterID: 324572))
        await viewModel.load(api: api)
        let documentBefore = viewModel.document

        viewModel.updateParagraphCommentLocator(
            ParagraphCommentLocator(
                bookID: 1338,
                chapterID: 324572,
                bodyVersion: 9,
                paragraphNo: 1,
                paragraphHash: "hash-1-new"
            )
        )

        XCTAssertEqual(viewModel.document, documentBefore)
        let target = viewModel.paragraphCommentTarget(for: 1)
        XCTAssertEqual(target?.locator.bodyVersion, 9)
        XCTAssertEqual(target?.locator.paragraphHash, "hash-1-new")
    }

    func testParagraphCommentTargetIsNilWhenHashMissing() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 324572))]
        api.chapterParagraphsResponses = [
            .success(makeDocument(
                blocks: [
                    paragraph(number: 1, text: "第一段", range: 0..<3, hash: nil, count: 0)
                ],
                selectionBodyVersion: 7
            ))
        ]
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1338, bookTitle: "测试书", chapterID: 324572))
        await viewModel.load(api: api)

        XCTAssertNil(viewModel.paragraphCommentTarget(for: 1))
        XCTAssertEqual(viewModel.paragraphDescriptors.first?.hasHash, false)
    }

    private func paragraph(
        number: Int,
        text: String,
        range: Range<Int>?,
        hash: String?,
        count: Int
    ) -> ReaderBlock {
        .paragraph(ParagraphBlock(
            number: number,
            text: text,
            indentEm: 0,
            spacingBefore: 0,
            spacingAfter: 0,
            anchorRange: range,
            paragraphHash: hash,
            commentCount: count
        ))
    }

    private func makeDocument(
        blocks: [ReaderBlock],
        selectionBodyVersion: Int,
        anchor: ReadingAnchor? = nil
    ) -> ChapterDocument {
        ChapterDocument(
            id: 324572,
            bookID: 1338,
            volumeID: 9,
            title: "第二章",
            chapterNo: 2,
            bodyVersion: 3,
            selectionBodyVersion: selectionBodyVersion,
            blocks: blocks,
            anchor: anchor,
            anchorQuality: anchor == nil ? .none : .paragraphOnly
        )
    }

    private func detail(id: Int) -> ChapterDetail {
        ChapterDetail(
            id: id,
            bookID: 1338,
            volumeID: 9,
            title: "第\(id)章",
            chapterNo: 2,
            access: .publicAccess,
            wordCount: 1000,
            body: ChapterBody(
                bodyVersion: 3,
                charCount: 0,
                bodyText: "",
                bodyHTML: "",
                readingAnchor: nil,
                paragraphs: []
            ),
            previousChapterID: nil,
            nextChapterID: nil
        )
    }
}
