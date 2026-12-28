import Foundation
import XCTest
@testable import LKS

@MainActor
final class BookmarkSyncTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("bookmark-sync-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
        try super.tearDownWithError()
    }

    func testMigrateLocalBookmarksToEmptyServer() async throws {
        let store = BookmarkStore(directory: directory)
        let local = Bookmark(
            id: UUID(),
            bookID: 1,
            chapterID: 81,
            chapterTitle: "第81章",
            volumeTitle: "第一卷",
            absoluteTextOffset: 42,
            progressPercent: 12.5,
            createdAt: .now
        )
        try await store.save(local)

        let api = FakeAPIClient()
        api.serverBookmarks = []
        api.addedBookmarkID = "bm-9"
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 81))
        viewModel.configure(bookmarkStore: store, chapterCache: nil)

        await viewModel.loadBookmarks(api: api, isLoggedIn: true)

        let calls = api.addBookmarkCalls
        XCTAssertEqual(calls.count, 1)
        XCTAssertEqual(calls.first?.chapterID, 81)
        XCTAssertEqual(calls.first?.position, 42)
        XCTAssertEqual(viewModel.bookmarks.count, 1)
        XCTAssertEqual(viewModel.bookmarks.first?.serverID, "bm-9")
        XCTAssertNil(viewModel.bookmarkSyncError)
    }

    func testServerReadOverwritesLocalCacheAndReconcilesServerIDs() async throws {
        let store = BookmarkStore(directory: directory)
        let stale = Bookmark(
            id: UUID(),
            bookID: 1,
            chapterID: 90,
            chapterTitle: "旧章节",
            volumeTitle: "",
            absoluteTextOffset: 10,
            progressPercent: 1,
            createdAt: .now,
            serverID: "stale"
        )
        try await store.save(stale)

        let api = FakeAPIClient()
        api.serverBookmarks = [
            Bookmark(
                id: UUID(),
                bookID: 1,
                chapterID: 81,
                chapterTitle: "第81章",
                volumeTitle: "第一卷",
                absoluteTextOffset: 42,
                progressPercent: 12.5,
                createdAt: .now,
                serverID: "bm-9",
                label: "重点"
            )
        ]
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 81))
        viewModel.configure(bookmarkStore: store, chapterCache: nil)

        await viewModel.loadBookmarks(api: api, isLoggedIn: true)

        XCTAssertEqual(api.addBookmarkCalls.count, 0)
        XCTAssertEqual(viewModel.bookmarks.map(\.chapterID), [81])
        XCTAssertEqual(viewModel.bookmarks.first?.serverID, "bm-9")
        XCTAssertEqual(viewModel.bookmarks.first?.label, "重点")
        let stored = try await store.bookmarks(bookID: 1)
        XCTAssertEqual(stored.map(\.chapterID), [81])
    }

    func testServerReadFailureFallsBackToLocalCache() async throws {
        let store = BookmarkStore(directory: directory)
        let local = Bookmark(
            id: UUID(),
            bookID: 1,
            chapterID: 81,
            chapterTitle: "第81章",
            volumeTitle: "",
            absoluteTextOffset: 42,
            progressPercent: 12.5,
            createdAt: .now
        )
        try await store.save(local)

        let api = FakeAPIClient()
        api.serverBookmarksError = APIError.network("离线")
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 81))
        viewModel.configure(bookmarkStore: store, chapterCache: nil)

        await viewModel.loadBookmarks(api: api, isLoggedIn: true)

        XCTAssertEqual(viewModel.bookmarks.map(\.id), [local.id])
        XCTAssertNotNil(viewModel.bookmarkSyncError)
    }

    func testAddBookmarkWritesServerFirstAndKeepsLocalOnFailure() async throws {
        let store = BookmarkStore(directory: directory)
        let api = FakeAPIClient()
        api.chapterDetailResponses = [.success(makeDetail(id: 81))]
        api.chapterParagraphsResponses = [.success(makeDocument(id: 81))]
        api.addedBookmarkID = "bm-7"
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 81))
        viewModel.configure(bookmarkStore: store, chapterCache: nil)
        await viewModel.load(api: api)
        let added = await viewModel.addBookmark(anchorOffset: 5, progressPercent: 10, api: api, isLoggedIn: true)

        XCTAssertTrue(added)
        XCTAssertEqual(api.addBookmarkCalls.count, 1)
        XCTAssertEqual(viewModel.bookmarks.first?.serverID, "bm-7")

        api.addedBookmarkError = APIError.network("写入失败")
        let failed = await viewModel.addBookmark(anchorOffset: 20, progressPercent: 20, api: api, isLoggedIn: true)
        XCTAssertFalse(failed)
        XCTAssertEqual(viewModel.bookmarks.count, 1, "站点写入失败时不应落本地")
        XCTAssertNotNil(viewModel.bookmarkSyncError)
    }

    func testDeleteBookmarkSyncsToServerAndKeepsOnFailure() async throws {
        let store = BookmarkStore(directory: directory)
        let saved = Bookmark(
            id: UUID(),
            bookID: 1,
            chapterID: 81,
            chapterTitle: "第81章",
            volumeTitle: "",
            absoluteTextOffset: 42,
            progressPercent: 12.5,
            createdAt: .now,
            serverID: "bm-7"
        )
        try await store.save(saved)

        let api = FakeAPIClient()
        let viewModel = ReaderViewModel(target: ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 81))
        viewModel.configure(bookmarkStore: store, chapterCache: nil)
        await viewModel.loadBookmarks()

        let removed = await viewModel.deleteBookmark(id: saved.id, api: api)
        XCTAssertTrue(removed)
        XCTAssertEqual(api.deletedBookmarkCalls, ["bm-7"])
        XCTAssertTrue(viewModel.bookmarks.isEmpty)

        try await store.save(saved)
        await viewModel.loadBookmarks()
        api.deletedBookmarkError = APIError.network("删除失败")
        let kept = await viewModel.deleteBookmark(id: saved.id, api: api)
        XCTAssertFalse(kept)
        XCTAssertEqual(viewModel.bookmarks.map(\.id), [saved.id], "站点删除失败时应保留本机记录")
    }

    func testGuestUsesLocalFlowWithoutServerCalls() async throws {
        let store = BookmarkStore(directory: directory)
        let api = FakeAPIClient()
        let target = ReaderTarget(bookID: 1, bookTitle: "测试书", chapterID: 81)
        let guestViewModel = ReaderViewModel(target: target)
        guestViewModel.configure(bookmarkStore: store, chapterCache: nil)
        await guestViewModel.prepare(
            api: api,
            settingsStore: ReaderSettingsStore(directory: directory),
            progressStore: ProgressStore(directory: directory),
            bookmarkStore: store,
            chapterCache: ChapterCache(directory: directory),
            libraryStore: nil,
            isLoggedIn: false
        )
        await guestViewModel.loadBookmarks(api: api)
        XCTAssertEqual(api.serverBookmarkCalls.count, 0)
    }

    private func makeDetail(id: Int) -> ChapterDetail {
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
            previousChapterID: nil,
            nextChapterID: nil
        )
    }

    private func makeDocument(id: Int) -> ChapterDocument {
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
