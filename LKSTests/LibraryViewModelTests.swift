import XCTest
@testable import LKS

@MainActor
final class LibraryViewModelTests: XCTestCase {
    func testGuestLoadsLocalShelfAndHistory() async throws {
        let store = makeStore()
        try await store.saveShelf([
            Self.shelfRecord(bookID: 1, title: "甲", addedAt: Date(timeIntervalSince1970: 100)),
            Self.shelfRecord(bookID: 2, title: "乙", addedAt: Date(timeIntervalSince1970: 200))
        ])
        try await store.saveHistory([
            Self.historyRecord(bookID: 1, lastReadAt: Date(timeIntervalSince1970: 100)),
            Self.historyRecord(bookID: 2, lastReadAt: Date(timeIntervalSince1970: 300))
        ])

        let api = FakeAPIClient()
        let viewModel = LibraryViewModel()
        await viewModel.load(store: store, api: api, isLoggedIn: false)

        XCTAssertEqual(Set(viewModel.shelf.map(\.bookID)), [1, 2])
        XCTAssertEqual(viewModel.sortedHistory.map(\.bookID), [2, 1])
        XCTAssertEqual(api.bookshelfCallCount, 0)
        XCTAssertEqual(api.historyCallCount, 0)
    }

    func testShelfFilters() async throws {
        let store = makeStore()
        try await store.saveShelf([
            Self.shelfRecord(bookID: 1, isFinished: false, isCached: false),
            Self.shelfRecord(bookID: 2, isFinished: true, isCached: true),
            Self.shelfRecord(bookID: 3, isFinished: false, isCached: true)
        ])

        let viewModel = LibraryViewModel()
        await viewModel.load(store: store, api: FakeAPIClient(), isLoggedIn: false)

        viewModel.shelfFilter = .all
        XCTAssertEqual(Set(viewModel.filteredShelf.map(\.bookID)), [1, 2, 3])

        viewModel.shelfFilter = .reading
        XCTAssertEqual(Set(viewModel.filteredShelf.map(\.bookID)), [1, 3])

        viewModel.shelfFilter = .finished
        XCTAssertEqual(viewModel.filteredShelf.map(\.bookID), [2])

        viewModel.shelfFilter = .cached
        XCTAssertEqual(Set(viewModel.filteredShelf.map(\.bookID)), [2, 3])
    }

    func testLoggedInSyncMergesRemoteShelfIntoLocalSnapshot() async throws {
        let store = makeStore()
        try await store.saveShelf([
            Self.shelfRecord(bookID: 1, title: "旧名", progressPercent: 0.4, isFinished: false)
        ])
        let api = FakeAPIClient()
        api.bookshelfPage = Self.page(books: [
            Book(id: 1, title: "新名", authorName: "作者甲"),
            Book(id: 2, title: "新书", authorName: "作者乙")
        ])
        api.historyPage = Self.page(books: [])

        let viewModel = LibraryViewModel()
        await viewModel.load(store: store, api: api, isLoggedIn: true)

        XCTAssertEqual(Set(viewModel.shelf.map(\.bookID)), [1, 2])
        let merged = try XCTUnwrap(viewModel.shelf.first { $0.bookID == 1 })
        XCTAssertEqual(merged.title, "新名")
        XCTAssertEqual(merged.progressPercent, 0.4)

        let persisted = try await store.shelf()
        XCTAssertEqual(Set(persisted.map(\.bookID)), [1, 2])
    }

    func testLoggedInSyncMergesHistoryAndKeepsLocalChapter() async throws {
        let store = makeStore()
        let localReadAt = Date(timeIntervalSince1970: 500)
        try await store.saveHistory([
            Self.historyRecord(bookID: 1, chapterID: 7, chapterTitle: "第七章", lastReadAt: localReadAt, progressPercent: 0.6)
        ])
        let api = FakeAPIClient()
        api.bookshelfPage = Self.page(books: [])
        api.historyPage = Self.page(books: [
            Book(id: 2, title: "远程书", authorName: "作者"),
            Book(id: 1, title: "本地书", authorName: "作者")
        ])

        let viewModel = LibraryViewModel()
        await viewModel.load(store: store, api: api, isLoggedIn: true)

        XCTAssertEqual(viewModel.sortedHistory.map(\.bookID), [2, 1])
        let local = try XCTUnwrap(viewModel.sortedHistory.first { $0.bookID == 1 })
        XCTAssertEqual(local.chapterID, 7)
        XCTAssertEqual(local.chapterTitle, "第七章")
        XCTAssertEqual(local.progressPercent, 0.6)
    }

    func testUnauthorizedSyncLeavesLocalDataWithoutError() async throws {
        let store = makeStore()
        try await store.saveShelf([Self.shelfRecord(bookID: 5)])
        let api = FakeAPIClient()
        api.bookshelfError = APIError.unauthorized
        let viewModel = LibraryViewModel()

        await viewModel.load(store: store, api: api, isLoggedIn: true)

        XCTAssertEqual(viewModel.shelf.map(\.bookID), [5])
        XCTAssertNil(viewModel.errorMessage)
    }

    func testCancelledSyncLeavesLocalDataWithoutError() async throws {
        let store = makeStore()
        try await store.saveShelf([Self.shelfRecord(bookID: 5)])
        let api = FakeAPIClient()
        api.bookshelfError = APIError.cancelled
        let viewModel = LibraryViewModel()

        await viewModel.load(store: store, api: api, isLoggedIn: true)

        XCTAssertEqual(viewModel.shelf.map(\.bookID), [5])
        XCTAssertNil(viewModel.errorMessage)
    }

    func testCancelledRemoveFromShelfKeepsShelfWithoutError() async throws {
        let store = makeStore()
        try await store.saveShelf([Self.shelfRecord(bookID: 9)])
        let api = FakeAPIClient()
        api.toggleShelfError = APIError.cancelled
        let viewModel = LibraryViewModel()
        await viewModel.load(store: store, api: api, isLoggedIn: false)

        await viewModel.removeFromShelf(bookID: 9, store: store, api: api, isLoggedIn: true)

        XCTAssertEqual(viewModel.shelf.map(\.bookID), [9])
        XCTAssertNil(viewModel.errorMessage)
    }

    func testCancelledDeleteHistoryKeepsHistoryWithoutError() async throws {
        let store = makeStore()
        try await store.saveHistory([Self.historyRecord(bookID: 5)])
        let api = FakeAPIClient()
        api.deleteHistoryError = APIError.cancelled
        let viewModel = LibraryViewModel()
        await viewModel.load(store: store, api: api, isLoggedIn: false)

        await viewModel.deleteHistory(bookID: 5, store: store, api: api, isLoggedIn: true)

        XCTAssertEqual(viewModel.history.map(\.bookID), [5])
        XCTAssertNil(viewModel.errorMessage)
    }

    func testGuestRemoveFromShelfUpdatesLocalStore() async throws {
        let store = makeStore()
        try await store.saveShelf([Self.shelfRecord(bookID: 9)])
        let api = FakeAPIClient()
        let viewModel = LibraryViewModel()
        await viewModel.load(store: store, api: api, isLoggedIn: false)

        await viewModel.removeFromShelf(bookID: 9, store: store, api: api, isLoggedIn: false)

        XCTAssertTrue(viewModel.shelf.isEmpty)
        let remainingShelf = try await store.shelf()
        XCTAssertTrue(remainingShelf.isEmpty)
        XCTAssertEqual(viewModel.feedback, "已移出书架")
        XCTAssertTrue(api.toggleShelfCalls.isEmpty)
    }

    func testLoggedInRemoveFromShelfCallsAPI() async throws {
        let store = makeStore()
        try await store.saveShelf([Self.shelfRecord(bookID: 9)])
        let api = FakeAPIClient()
        let viewModel = LibraryViewModel()
        await viewModel.load(store: store, api: api, isLoggedIn: false)

        await viewModel.removeFromShelf(bookID: 9, store: store, api: api, isLoggedIn: true)

        XCTAssertEqual(api.toggleShelfCalls, [FakeAPIClient.ShelfCall(bookID: 9, add: false)])
        XCTAssertTrue(viewModel.shelf.isEmpty)
    }

    func testDeleteHistoryRemovesLocalRecord() async throws {
        let store = makeStore()
        try await store.saveHistory([Self.historyRecord(bookID: 5)])
        let api = FakeAPIClient()
        let viewModel = LibraryViewModel()
        await viewModel.load(store: store, api: api, isLoggedIn: false)

        await viewModel.deleteHistory(bookID: 5, store: store, api: api, isLoggedIn: true)

        XCTAssertEqual(api.deletedHistoryBookIDs, [5])
        XCTAssertTrue(viewModel.history.isEmpty)
        let remainingHistory = try await store.history()
        XCTAssertTrue(remainingHistory.isEmpty)
        XCTAssertEqual(viewModel.feedback, "已删除阅读记录")
    }

    private func makeStore() -> LibraryStore {
        LibraryStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true))
    }

    private static func page(books: [Book]) -> BookPage {
        BookPage(books: books, page: 1, pageSize: 50, hasNext: false, total: books.count)
    }

    private static func shelfRecord(
        bookID: Int,
        title: String = "书",
        addedAt: Date = Date(timeIntervalSince1970: 0),
        progressPercent: Double = 0,
        isFinished: Bool = false,
        isCached: Bool = false
    ) -> ShelfRecord {
        ShelfRecord(
            bookID: bookID,
            title: title,
            authorName: "作者",
            coverURL: nil,
            addedAt: addedAt,
            lastReadAt: nil,
            progressPercent: progressPercent,
            isFinished: isFinished,
            isCached: isCached
        )
    }

    private static func historyRecord(
        bookID: Int,
        chapterID: Int = 1,
        chapterTitle: String = "第一章",
        lastReadAt: Date = Date(timeIntervalSince1970: 0),
        progressPercent: Double = 0
    ) -> HistoryRecord {
        HistoryRecord(
            bookID: bookID,
            title: "书\(bookID)",
            authorName: "作者",
            coverURL: nil,
            chapterID: chapterID,
            chapterTitle: chapterTitle,
            lastReadAt: lastReadAt,
            progressPercent: progressPercent
        )
    }
}
