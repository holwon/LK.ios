import XCTest
@testable import LKS

@MainActor
final class ReaderChapterNavigationFallbackTests: XCTestCase {
    func testAuthenticatedDetailDerivesNeighborsAcrossPaginatedVolumesAndChapters() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 103))]
        api.chapterParagraphsResponses = [.success(document(id: 103))]
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 10, title: "第一卷")], hasNext: true)),
            .success(VolumePage(volumes: [Volume(id: 11, title: "第二卷")], hasNext: false))
        ]
        api.volumeChaptersByVolume = [
            10: [
                .success(
                    ChapterPage(
                        chapters: [chapter(101, volumeID: 10), chapter(102, volumeID: 10)],
                        hasNext: true
                    )
                ),
                .success(ChapterPage(chapters: [chapter(103, volumeID: 10)], hasNext: false))
            ],
            11: [
                .success(ChapterPage(chapters: [chapter(201, volumeID: 11)], hasNext: false))
            ]
        ]

        let viewModel = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 103)
        )
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.currentChapterID, 103)
        XCTAssertEqual(viewModel.previousChapterID, 102)
        XCTAssertEqual(viewModel.nextChapterID, 201)
        XCTAssertTrue(viewModel.canGoPrevious)
        XCTAssertTrue(viewModel.canGoNext)
        XCTAssertEqual(api.bookVolumesCallCount, 2)
        XCTAssertEqual(
            api.volumeChapterRequests.map { "\($0.volumeID)-\($0.page)" }.sorted(),
            ["10-1", "10-2", "11-1"]
        )
    }

    func testCatalogBoundaryChaptersHaveNoOutgoingNeighbors() async {
        let firstAPI = FakeAPIClient()
        firstAPI.chapterDetailResponses = [.success(detail(id: 101))]
        firstAPI.chapterParagraphsResponses = [.success(document(id: 101))]
        firstAPI.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 10, title: "第一卷")], hasNext: false))
        ]
        firstAPI.volumeChaptersResponses = [
            .success(
                ChapterPage(
                    chapters: [chapter(101, volumeID: 10), chapter(102, volumeID: 10)],
                    hasNext: false
                )
            )
        ]

        let first = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 101)
        )
        await first.load(api: firstAPI)

        XCTAssertEqual(first.phase, .loaded)
        XCTAssertNil(first.previousChapterID)
        XCTAssertEqual(first.nextChapterID, 102)
        XCTAssertFalse(first.canGoPrevious)
        XCTAssertTrue(first.canGoNext)

        let lastAPI = FakeAPIClient()
        lastAPI.chapterDetailResponses = [.success(detail(id: 102))]
        lastAPI.chapterParagraphsResponses = [.success(document(id: 102))]
        lastAPI.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 10, title: "第一卷")], hasNext: false))
        ]
        lastAPI.volumeChaptersResponses = [
            .success(
                ChapterPage(
                    chapters: [chapter(101, volumeID: 10), chapter(102, volumeID: 10)],
                    hasNext: false
                )
            )
        ]

        let last = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 102)
        )
        await last.load(api: lastAPI)

        XCTAssertEqual(last.phase, .loaded)
        XCTAssertEqual(last.previousChapterID, 101)
        XCTAssertNil(last.nextChapterID)
        XCTAssertTrue(last.canGoPrevious)
        XCTAssertFalse(last.canGoNext)
    }

    func testCatalogIsFetchedOnceAndReusedAcrossChapterLoads() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [
            .success(detail(id: 101)),
            .success(detail(id: 102))
        ]
        api.chapterParagraphsResponses = [
            .success(document(id: 101)),
            .success(document(id: 102))
        ]
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 10, title: "第一卷")], hasNext: false))
        ]
        api.volumeChaptersResponses = [
            .success(
                ChapterPage(
                    chapters: [
                        chapter(101, volumeID: 10),
                        chapter(102, volumeID: 10),
                        chapter(103, volumeID: 10)
                    ],
                    hasNext: false
                )
            )
        ]

        let viewModel = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 101)
        )
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.nextChapterID, 102)
        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)

        await viewModel.goToNext(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.currentChapterID, 102)
        XCTAssertEqual(viewModel.previousChapterID, 101)
        XCTAssertEqual(viewModel.nextChapterID, 103)
        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)
    }

    func testCachedChapterWithoutNavigationDerivesNeighborsFromCatalog() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ChapterCache(directory: directory)
        try await cache.store(bookID: 1, detail: detail(id: 102), document: document(id: 102))

        let api = FakeAPIClient()
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 10, title: "第一卷")], hasNext: false))
        ]
        api.volumeChaptersResponses = [
            .success(
                ChapterPage(
                    chapters: [
                        chapter(101, volumeID: 10),
                        chapter(102, volumeID: 10),
                        chapter(103, volumeID: 10)
                    ],
                    hasNext: false
                )
            )
        ]

        let viewModel = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 102)
        )
        viewModel.configure(bookmarkStore: nil, chapterCache: cache)

        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertFalse(viewModel.isOfflineContent)
        XCTAssertEqual(viewModel.document?.id, 102)
        XCTAssertEqual(viewModel.previousChapterID, 101)
        XCTAssertEqual(viewModel.nextChapterID, 103)
        XCTAssertTrue(viewModel.canGoPrevious)
        XCTAssertTrue(viewModel.canGoNext)
    }

    func testCatalogFailureKeepsChapterLoadedAndRetriesOnNextChapterLoad() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [
            .success(detail(id: 101)),
            .success(detail(id: 102)),
            .success(detail(id: 102))
        ]
        api.chapterParagraphsResponses = [
            .success(document(id: 101)),
            .success(document(id: 102)),
            .success(document(id: 102))
        ]
        api.bookVolumesResponses = [
            .failure(APIError.cancelled),
            .failure(APIError.network("断网")),
            .success(VolumePage(volumes: [Volume(id: 10, title: "第一卷")], hasNext: false))
        ]
        api.volumeChaptersResponses = [
            .success(
                ChapterPage(
                    chapters: [chapter(101, volumeID: 10), chapter(102, volumeID: 10)],
                    hasNext: false
                )
            )
        ]

        let viewModel = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 101)
        )
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.document?.id, 101)
        XCTAssertNil(viewModel.previousChapterID)
        XCTAssertNil(viewModel.nextChapterID)
        XCTAssertFalse(viewModel.canGoPrevious)
        XCTAssertFalse(viewModel.canGoNext)

        await viewModel.loadChapter(chapterID: 102, api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.document?.id, 102)
        XCTAssertNil(viewModel.previousChapterID)
        XCTAssertNil(viewModel.nextChapterID)
        XCTAssertEqual(api.bookVolumesCallCount, 2)

        await viewModel.loadChapter(chapterID: 102, api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.document?.id, 102)
        XCTAssertEqual(viewModel.previousChapterID, 101)
        XCTAssertNil(viewModel.nextChapterID)
        XCTAssertTrue(viewModel.canGoPrevious)
        XCTAssertFalse(viewModel.canGoNext)
        XCTAssertEqual(api.bookVolumesCallCount, 3)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)
    }

    private func detail(
        id: Int,
        access: ChapterAccess = .publicAccess,
        previous: Int? = nil,
        next: Int? = nil
    ) -> ChapterDetail {
        ChapterDetail(
            id: id,
            bookID: 1,
            volumeID: 10,
            title: "第\(id)章",
            chapterNo: id,
            access: access,
            wordCount: 1000,
            body: ChapterBody(
                bodyVersion: 1,
                charCount: 0,
                bodyText: "",
                bodyHTML: "",
                readingAnchor: nil,
                paragraphs: []
            ),
            previousChapterID: previous,
            nextChapterID: next
        )
    }

    private func document(id: Int) -> ChapterDocument {
        ChapterDocument(
            id: id,
            bookID: 1,
            volumeID: 10,
            title: "第\(id)章",
            chapterNo: id,
            bodyVersion: 1,
            blocks: [
                .paragraph(
                    ParagraphBlock(
                        number: 1,
                        text: "正文",
                        indentEm: 2,
                        spacingBefore: 0,
                        spacingAfter: 12,
                        anchorRange: 0..<2
                    )
                )
            ],
            anchor: nil,
            anchorQuality: .none
        )
    }

    private func chapter(_ id: Int, volumeID: Int) -> ChapterSummary {
        ChapterSummary(
            id: id,
            bookID: 1,
            volumeID: volumeID,
            title: "第\(id)章",
            chapterNo: id,
            wordCount: 1000,
            access: .publicAccess
        )
    }
}
