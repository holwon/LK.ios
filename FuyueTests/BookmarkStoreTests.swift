import XCTest
@testable import Fuyue

final class BookmarkStoreTests: XCTestCase {
    func testSaveLoadAndSortByCreationTime() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let older = bookmark(id: UUID(), bookID: 1, chapterID: 1, createdAt: Date(timeIntervalSince1970: 100))
        let newer = bookmark(id: UUID(), bookID: 1, chapterID: 2, createdAt: Date(timeIntervalSince1970: 200))
        let otherBook = bookmark(id: UUID(), bookID: 2, chapterID: 3, createdAt: Date(timeIntervalSince1970: 300))

        let store = BookmarkStore(directory: directory)
        try await store.save(older)
        try await store.save(newer)
        try await store.save(otherBook)

        let bookmarks = try await store.bookmarks(bookID: 1)
        let all = try await store.all()
        XCTAssertEqual(bookmarks.map(\.chapterID), [2, 1])
        XCTAssertEqual(all.count, 3)

        let reopened = BookmarkStore(directory: directory)
        let reopenedBookmarks = try await reopened.bookmarks(bookID: 1)
        XCTAssertEqual(reopenedBookmarks.map(\.chapterID), [2, 1])
    }

    func testRemoveDeletesOnlyMatchingBookmark() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let first = bookmark(id: UUID(), bookID: 1, chapterID: 1, createdAt: .now)
        let second = bookmark(id: UUID(), bookID: 1, chapterID: 2, createdAt: .now)
        let store = BookmarkStore(directory: directory)
        try await store.save(first)
        try await store.save(second)

        try await store.remove(id: first.id)

        let remaining = try await store.all()
        XCTAssertEqual(remaining.map(\.id), [second.id])
    }

    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    private func bookmark(id: UUID, bookID: Int, chapterID: Int, createdAt: Date) -> Bookmark {
        Bookmark(
            id: id,
            bookID: bookID,
            chapterID: chapterID,
            chapterTitle: "第\(chapterID)章",
            volumeTitle: "第一卷",
            absoluteTextOffset: chapterID * 100,
            progressPercent: Double(chapterID),
            createdAt: createdAt
        )
    }
}
