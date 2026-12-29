import XCTest
@testable import LKS

@MainActor
final class ReaderCatalogTests: XCTestCase {
    func testLoadCatalogBuildsVolumesWithChaptersAndTitles() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 10, title: "第一卷", chapterCount: 5)], hasNext: true)),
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

        let viewModel = makeViewModel(chapterID: 101)
        await viewModel.loadCatalog(api: api)

        guard case .loaded(let volumes) = viewModel.catalogState else {
            return XCTFail("目录应加载成功")
        }
        XCTAssertEqual(volumes.map(\.id), [10, 11])
        XCTAssertEqual(volumes[0].title, "第一卷")
        XCTAssertEqual(volumes[0].chapterCount, 5)
        XCTAssertEqual(volumes[0].chapters.map(\.id), [101, 102, 103])
        XCTAssertEqual(volumes[1].title, "第二卷")
        XCTAssertEqual(volumes[1].chapterCount, 1)
        XCTAssertEqual(volumes[1].chapters.map(\.id), [201])
        XCTAssertEqual(api.bookVolumesCallCount, 2)
        XCTAssertEqual(api.volumeChaptersCallCount, 3)
        XCTAssertEqual(
            api.volumeChapterRequests.map { "\($0.volumeID)-\($0.page)" }.sorted(),
            ["10-1", "10-2", "11-1"]
        )

        let titles = await viewModel.chapterTitlesByID(api: api)
        XCTAssertEqual(titles[101], "第101章")
        XCTAssertEqual(titles[102], "第102章")
        XCTAssertEqual(titles[103], "第103章")
        XCTAssertEqual(titles[201], "第201章")
        XCTAssertEqual(api.bookVolumesCallCount, 2)
        XCTAssertEqual(api.volumeChaptersCallCount, 3)
    }

    func testSecondLoadCatalogReusesLoadedState() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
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

        let viewModel = makeViewModel(chapterID: 101)
        await viewModel.loadCatalog(api: api)

        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)

        await viewModel.loadCatalog(api: api)

        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)
        guard case .loaded(let volumes) = viewModel.catalogState else {
            return XCTFail("目录应保持加载成功")
        }
        XCTAssertEqual(volumes.first?.chapters.map(\.id), [101, 102])
    }

    func testLoadCatalogFailureThenRetrySucceeds() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
            .failure(APIError.network("断网")),
            .success(VolumePage(volumes: [Volume(id: 10, title: "第一卷")], hasNext: false))
        ]
        api.volumeChaptersResponses = [
            .success(ChapterPage(chapters: [chapter(101, volumeID: 10)], hasNext: false))
        ]

        let viewModel = makeViewModel(chapterID: 101)
        await viewModel.loadCatalog(api: api)

        XCTAssertEqual(viewModel.catalogState, .failed)
        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 0)

        await viewModel.retryCatalog(api: api)

        guard case .loaded(let volumes) = viewModel.catalogState else {
            return XCTFail("重试后目录应加载成功")
        }
        XCTAssertEqual(volumes.first?.chapters.map(\.id), [101])
        XCTAssertEqual(api.bookVolumesCallCount, 2)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)
    }

    func testLoadCatalogWithNoVolumesFails() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [], hasNext: false))
        ]

        let viewModel = makeViewModel(chapterID: 101)
        await viewModel.loadCatalog(api: api)

        XCTAssertEqual(viewModel.catalogState, .failed)
        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 0)
    }

    func testNavigationTriggeredFetchPopulatesCatalogState() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 102))]
        api.chapterParagraphsResponses = [.success(document(id: 102))]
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

        let viewModel = makeViewModel(chapterID: 102)
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.previousChapterID, 101)
        XCTAssertEqual(viewModel.nextChapterID, 103)
        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)
        guard case .loaded(let volumes) = viewModel.catalogState else {
            return XCTFail("导航触发的目录请求应填充目录状态")
        }
        XCTAssertEqual(volumes.first?.chapters.map(\.id), [101, 102, 103])

        await viewModel.loadCatalog(api: api)

        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)
    }

    func testCatalogChapterIDsAndChapterTitlesShareLoadedState() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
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

        let viewModel = makeViewModel(chapterID: 101)
        let ids = await viewModel.catalogChapterIDs(api: api)

        XCTAssertEqual(ids, [101, 102])
        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)

        let titles = await viewModel.chapterTitlesByID(api: api)

        XCTAssertEqual(titles, [101: "第101章", 102: "第102章"])
        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)
    }

    func testChapterTitlesThenCatalogChapterIDsShareLoadedState() async {
        let api = FakeAPIClient()
        api.bookVolumesResponses = [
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

        let viewModel = makeViewModel(chapterID: 101)
        let titles = await viewModel.chapterTitlesByID(api: api)

        XCTAssertEqual(titles, [101: "第101章", 102: "第102章"])
        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)

        let ids = await viewModel.catalogChapterIDs(api: api)

        XCTAssertEqual(ids, [101, 102])
        XCTAssertEqual(api.bookVolumesCallCount, 1)
        XCTAssertEqual(api.volumeChaptersCallCount, 1)
    }

    private func makeViewModel(chapterID: Int) -> ReaderViewModel {
        ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: chapterID)
        )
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
