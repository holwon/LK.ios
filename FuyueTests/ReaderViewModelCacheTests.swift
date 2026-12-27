import XCTest
@testable import Fuyue

@MainActor
final class ReaderViewModelCacheTests: XCTestCase {
    func testCachedChapterLoadsWithoutNetwork() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ChapterCache(directory: directory)
        let document = document(id: 71)
        try await cache.store(bookID: 1, detail: detail(id: 71), document: document)

        let api = FakeAPIClient()
        let viewModel = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 71)
        )
        viewModel.configure(bookmarkStore: nil, chapterCache: cache)

        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.document, document)
        XCTAssertFalse(viewModel.isOfflineContent)
        XCTAssertEqual(api.chapterDetailCallCount, 0)
        XCTAssertEqual(api.chapterParagraphsCallCount, 0)
    }

    func testExpiredCacheFallsBackWhenNetworkFails() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ChapterCache(directory: directory)
        try await cache.store(
            bookID: 1,
            detail: detail(id: 72),
            document: document(id: 72),
            savedAt: Date(timeIntervalSince1970: 0)
        )

        let api = FakeAPIClient()
        api.chapterDetailResponses = [.failure(APIError.network("断网"))]
        let viewModel = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 72)
        )
        viewModel.configure(bookmarkStore: nil, chapterCache: cache)

        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.document?.id, 72)
        XCTAssertTrue(viewModel.isOfflineContent)
        XCTAssertEqual(api.chapterDetailCallCount, 1)
    }

    func testNetworkSuccessWritesChapterCache() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ChapterCache(directory: directory)
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 73))]
        api.chapterParagraphsResponses = [.success(document(id: 73))]
        let viewModel = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 73)
        )
        viewModel.configure(bookmarkStore: nil, chapterCache: cache)

        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertFalse(viewModel.isOfflineContent)
        let cached = try await cache.chapter(bookID: 1, chapterID: 73)
        XCTAssertNotNil(cached)
        XCTAssertEqual(cached?.document.id, 73)
    }

    func testNoCacheAndNetworkFailureShowsError() async throws {
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.failure(APIError.network("断网"))]
        let viewModel = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 74)
        )

        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertFalse(viewModel.isOfflineContent)
    }

    func testNeighborChaptersArePrefetchedForInstantTurn() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ChapterCache(directory: directory)
        let api = FakeAPIClient()
        api.chapterDetailResponses = [
            .success(detail(id: 71, previous: nil, next: 72)),
            .success(detail(id: 72, previous: 71, next: 73))
        ]
        api.chapterParagraphsResponses = [
            .success(document(id: 71)),
            .success(document(id: 72))
        ]
        let viewModel = ReaderViewModel(
            target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 71)
        )
        viewModel.configure(bookmarkStore: nil, chapterCache: cache)

        await viewModel.load(api: api)
        for _ in 0..<50 {
            if (try? await cache.chapter(bookID: 1, chapterID: 72)) != nil {
                break
            }
            try await Task.sleep(nanoseconds: 20_000_000)
        }

        let nextCallsBefore = api.chapterParagraphsCallCount
        await viewModel.goToNext(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.currentChapterID, 72)
        XCTAssertEqual(api.chapterDetailCallCount, nextCallsBefore)
        XCTAssertEqual(api.chapterParagraphsCallCount, nextCallsBefore)
    }

    func testAddAndRemoveBookmarkPersists() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let bookmarkStore = BookmarkStore(directory: directory)
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(detail(id: 81))]
        api.chapterParagraphsResponses = [.success(document(id: 81))]
        api.bookVolumesResponses = [
            .success(
                VolumePage(
                    volumes: [Volume(id: 1, title: "第一卷")],
                    hasNext: false
                )
            )
        ]
        let target = ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 81)
        let viewModel = ReaderViewModel(target: target)
        viewModel.configure(bookmarkStore: bookmarkStore, chapterCache: nil)
        await viewModel.load(api: api)

        let added = await viewModel.addBookmark(
            anchorOffset: 42,
            progressPercent: 12.5,
            api: api
        )

        XCTAssertTrue(added)
        let bookmark = try XCTUnwrap(viewModel.bookmarks.first)
        XCTAssertEqual(bookmark.bookID, 1)
        XCTAssertEqual(bookmark.chapterID, 81)
        XCTAssertEqual(bookmark.chapterTitle, "第81章")
        XCTAssertEqual(bookmark.volumeTitle, "第一卷")
        XCTAssertEqual(bookmark.absoluteTextOffset, 42)
        XCTAssertEqual(bookmark.progressPercent, 12.5)
        XCTAssertEqual(viewModel.bookmark(in: 40..<60)?.id, bookmark.id)

        let reopened = ReaderViewModel(target: target)
        reopened.configure(bookmarkStore: bookmarkStore, chapterCache: nil)
        await reopened.loadBookmarks()
        XCTAssertEqual(reopened.bookmarks.map(\.id), [bookmark.id])

        await viewModel.deleteBookmark(id: bookmark.id)
        XCTAssertTrue(viewModel.bookmarks.isEmpty)
    }

    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    private func detail(id: Int, previous: Int? = nil, next: Int? = nil) -> ChapterDetail {
        ChapterDetail(
            id: id,
            bookID: 1,
            volumeID: 1,
            title: "第\(id)章",
            chapterNo: id,
            access: .publicAccess,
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
            volumeID: 1,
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
}
