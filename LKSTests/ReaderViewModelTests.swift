import XCTest
@testable import LKS

@MainActor
final class ReaderViewModelTests: XCTestCase {
    func testLoadUsesBootstrapResumeChapter() async {
        let api = FakeAPIClient()
        api.readerBootstrapResponses = [
            .success(bootstrap(defaultChapterID: 21, lastChapterID: 22))
        ]
        api.chapterDetailResponses = [.success(detail(id: 22))]
        api.chapterParagraphsResponses = [.success(document(id: 22, blocks: [paragraph("正文")]))]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: nil))
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.currentChapterID, 22)
        XCTAssertEqual(viewModel.chapterTitle, "第22章")
        XCTAssertEqual(api.readerBootstrapCallCount, 1)
        XCTAssertEqual(api.chapterDetailCallCount, 1)
        XCTAssertEqual(api.chapterParagraphsCallCount, 1)
    }

    func testLoadUsesBootstrapDefaultWhenNoResume() async {
        let api = FakeAPIClient()
        api.readerBootstrapResponses = [
            .success(bootstrap(defaultChapterID: 21, lastChapterID: nil))
        ]
        api.chapterDetailResponses = [.success(detail(id: 21))]
        api.chapterParagraphsResponses = [.success(document(id: 21, blocks: [paragraph("正文")]))]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: nil))
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.currentChapterID, 21)
        XCTAssertEqual(viewModel.phase, .loaded)
    }

    func testZeroChapterIDFallsBackToBootstrapDefault() async {
        let api = FakeAPIClient()
        api.readerBootstrapResponses = [
            .success(bootstrap(defaultChapterID: 21, lastChapterID: 0))
        ]
        api.chapterDetailResponses = [.success(detail(id: 21))]
        api.chapterParagraphsResponses = [.success(document(id: 21, blocks: [paragraph("正文")]))]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 0))
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.currentChapterID, 21)
        XCTAssertEqual(viewModel.phase, .loaded)
    }

    func testExplicitChapterDoesNotCallBootstrap() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 33))]
        api.chapterParagraphsResponses = [.success(document(id: 33, blocks: [paragraph("正文")]))]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 33))
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.currentChapterID, 33)
        XCTAssertEqual(api.readerBootstrapCallCount, 0)
    }

    func testLockedChapterDoesNotRequestParagraphs() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [
            .success(detail(id: 44, access: .coin(price: 20, unlocked: false)))
        ]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 44))
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .locked)
        XCTAssertNil(viewModel.document)
        XCTAssertEqual(viewModel.access, .coin(price: 20, unlocked: false))
        XCTAssertEqual(viewModel.access.lockLabel, "20 轻币")
        XCTAssertEqual(api.chapterDetailCallCount, 1)
        XCTAssertEqual(api.chapterParagraphsCallCount, 0)
    }

    func testBraveChapterIsLocked() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 45, access: .braveRequired))]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 45))
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .locked)
        XCTAssertEqual(viewModel.access.lockLabel, "勇者题")
        XCTAssertEqual(api.chapterParagraphsCallCount, 0)
    }

    func testBlocksKeepParagraphAndImageOrder() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 55))]
        api.chapterParagraphsResponses = [
            .success(document(id: 55, blocks: [
                paragraph("第一段"),
                image(assetID: 7),
                paragraph("第二段")
            ]))
        ]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 55))
        await viewModel.load(api: api)

        let blocks = viewModel.document?.blocks ?? []
        XCTAssertEqual(blocks.count, 3)
        guard case .paragraph(let first) = blocks[0] else {
            return XCTFail("第一块应为段落")
        }
        guard case .image(let second) = blocks[1] else {
            return XCTFail("第二块应为插图")
        }
        guard case .paragraph(let third) = blocks[2] else {
            return XCTFail("第三块应为段落")
        }
        XCTAssertEqual(first.text, "第一段")
        XCTAssertEqual(second.assetID, 7)
        XCTAssertEqual(third.text, "第二段")
    }

    func testPrepareRecordsLocalHistoryAndProgressUpdatesIt() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 33))]
        api.chapterParagraphsResponses = [.success(document(id: 33, blocks: [paragraph("正文")]))]

        let libraryStore = LibraryStore(directory: directory.appendingPathComponent("library", isDirectory: true))
        let settingsStore = ReaderSettingsStore(directory: directory.appendingPathComponent("settings", isDirectory: true))
        let progressStore = ProgressStore(directory: directory.appendingPathComponent("progress", isDirectory: true))
        let bookmarkStore = BookmarkStore(directory: directory.appendingPathComponent("bookmarks", isDirectory: true))
        let chapterCache = ChapterCache(directory: directory.appendingPathComponent("cache", isDirectory: true))

        let target = ReaderTarget(
            bookID: 1,
            bookTitle: "测试书",
            chapterID: 33,
            authorName: "测试作者",
            coverURL: URL(string: "https://example.test/cover.jpg")
        )
        let viewModel = ReaderViewModel(target: target)
        await viewModel.prepare(
            api: api,
            settingsStore: settingsStore,
            progressStore: progressStore,
            bookmarkStore: bookmarkStore,
            chapterCache: chapterCache,
            libraryStore: libraryStore,
            isLoggedIn: false
        )

        XCTAssertEqual(viewModel.phase, .loaded)
        let initialHistory = try await libraryStore.history()
        let initial = try XCTUnwrap(initialHistory.first { $0.bookID == 1 })
        XCTAssertEqual(initial.title, "测试书")
        XCTAssertEqual(initial.authorName, "测试作者")
        XCTAssertEqual(initial.chapterID, 33)
        XCTAssertEqual(initial.chapterTitle, "第33章")

        await viewModel.saveProgress(
            anchorOffset: nil,
            progressPercent: 45,
            store: progressStore,
            api: api,
            isLoggedIn: false
        )
        await progressStore.flush()

        let updatedHistory = try await libraryStore.history()
        let updated = try XCTUnwrap(updatedHistory.first { $0.bookID == 1 })
        XCTAssertEqual(updated.progressPercent, 0.45, accuracy: 0.0001)
    }

    func testNextAndPreviousUseChapterNavigation() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [
            .success(detail(id: 1, previous: 10, next: 2)),
            .success(detail(id: 2, previous: 1, next: nil))
        ]
        api.chapterParagraphsResponses = [
            .success(document(id: 1, blocks: [paragraph("第一章")])),
            .success(document(id: 2, blocks: [paragraph("第二章")]))
        ]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 1))
        await viewModel.load(api: api)

        XCTAssertTrue(viewModel.canGoPrevious)
        XCTAssertTrue(viewModel.canGoNext)

        await viewModel.goToNext(api: api)

        XCTAssertEqual(viewModel.currentChapterID, 2)
        XCTAssertTrue(viewModel.canGoPrevious)
        XCTAssertFalse(viewModel.canGoNext)
        XCTAssertEqual(api.chapterDetailCallCount, 2)
        XCTAssertEqual(api.chapterParagraphsCallCount, 2)
    }

    func testFailureShowsMessageAndRetryRecovers() async {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [
            .failure(APIError.network("断网")),
            .success(detail(id: 66))
        ]
        api.chapterParagraphsResponses = [.success(document(id: 66, blocks: [paragraph("正文")]))]

        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 66))
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))

        await viewModel.retry(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.currentChapterID, 66)
    }

    private func bootstrap(defaultChapterID: Int?, lastChapterID: Int?) -> ReaderBootstrap {
        ReaderBootstrap(
            bookID: 1,
            defaultChapterID: defaultChapterID,
            defaultVolumeID: 1,
            inShelf: false,
            lastChapterID: lastChapterID,
            lastProgressPercent: nil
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
            volumeID: 1,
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

    private func document(id: Int, blocks: [ReaderBlock]) -> ChapterDocument {
        ChapterDocument(
            id: id,
            bookID: 1,
            volumeID: 1,
            title: "第\(id)章",
            chapterNo: id,
            bodyVersion: 1,
            blocks: blocks,
            anchor: nil,
            anchorQuality: .none
        )
    }

    private func paragraph(_ text: String) -> ReaderBlock {
        .paragraph(
            ParagraphBlock(
                number: 1,
                text: text,
                indentEm: 2,
                spacingBefore: 0,
                spacingAfter: 12,
                anchorRange: nil
            )
        )
    }

    private func image(assetID: Int) -> ReaderBlock {
        .image(
            ImageBlock(
                assetID: assetID,
                sourceURL: URL(string: "https://example.test/\(assetID).jpg")!,
                aspectRatio: 1.5,
                anchorOffset: nil
            )
        )
    }
}
