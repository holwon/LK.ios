import XCTest
@testable import Fuyue

final class ChapterCacheTests: XCTestCase {
    func testStoreAndReadChapter() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ChapterCache(directory: directory)
        let detail = detail(id: 11)
        let document = document(id: 11)
        try await cache.store(bookID: 1, detail: detail, document: document)

        let cached = try await cache.chapter(bookID: 1, chapterID: 11)
        XCTAssertEqual(cached?.detail.title, detail.title)
        XCTAssertEqual(cached?.document, document)
        XCTAssertEqual(cached?.isExpired, false)
    }

    func testExpiredChapterIsReported() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ChapterCache(directory: directory)
        let savedAt = Date(timeIntervalSince1970: 0)
        try await cache.store(
            bookID: 1,
            detail: detail(id: 12),
            document: document(id: 12),
            savedAt: savedAt
        )

        let cached = try await cache.chapter(
            bookID: 1,
            chapterID: 12,
            now: savedAt.addingTimeInterval(8 * 24 * 60 * 60)
        )
        XCTAssertEqual(cached?.isExpired, true)
    }

    func testLRUEvictsLeastRecentlyUsedChapter() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let t0 = Date(timeIntervalSince1970: 0)
        let t1 = t0.addingTimeInterval(10)
        let t2 = t0.addingTimeInterval(20)
        let t3 = t0.addingTimeInterval(30)

        let probe = ChapterCache(directory: directory, capacity: .max)
        try await probe.store(bookID: 1, detail: detail(id: 1), document: document(id: 1), savedAt: t0)
        let sizeA = try await probe.totalSize()
        try await probe.store(bookID: 1, detail: detail(id: 2), document: document(id: 2), savedAt: t1)
        let sizeB = try await probe.totalSize() - sizeA

        let cache = ChapterCache(directory: directory, capacity: sizeA + sizeB)
        _ = try await cache.chapter(bookID: 1, chapterID: 1, now: t2)
        try await cache.store(bookID: 1, detail: detail(id: 3), document: document(id: 3), savedAt: t3)

        let evicted = try await cache.chapter(bookID: 1, chapterID: 2)
        let touched = try await cache.chapter(bookID: 1, chapterID: 1)
        let newest = try await cache.chapter(bookID: 1, chapterID: 3)
        XCTAssertNil(evicted)
        XCTAssertNotNil(touched)
        XCTAssertNotNil(newest)
    }

    func testScopesAreIsolated() async throws {
        let base = makeDirectory()
        defer { try? FileManager.default.removeItem(at: base) }

        let first = ChapterCache(directory: base.appendingPathComponent("uid-1", isDirectory: true))
        let second = ChapterCache(directory: base.appendingPathComponent("uid-2", isDirectory: true))
        try await first.store(bookID: 1, detail: detail(id: 21), document: document(id: 21))

        let firstHit = try await first.chapter(bookID: 1, chapterID: 21)
        let secondHit = try await second.chapter(bookID: 1, chapterID: 21)
        XCTAssertNotNil(firstHit)
        XCTAssertNil(secondHit)
    }

    func testStatisticsAndClearByBook() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ChapterCache(directory: directory)
        try await cache.store(bookID: 1, detail: detail(id: 31, bookID: 1), document: document(id: 31, bookID: 1))
        try await cache.store(bookID: 1, detail: detail(id: 32, bookID: 1), document: document(id: 32, bookID: 1))
        try await cache.store(bookID: 2, detail: detail(id: 33, bookID: 2), document: document(id: 33, bookID: 2))

        let statistics = try await cache.statistics()
        let totalSize = try await cache.totalSize()
        XCTAssertEqual(statistics.chapterCount, 3)
        XCTAssertEqual(statistics.imageCount, 0)
        XCTAssertGreaterThan(statistics.totalBytes, 0)
        XCTAssertEqual(statistics.totalBytes, totalSize)

        try await cache.clear(bookID: 1)

        let clearedFirst = try await cache.chapter(bookID: 1, chapterID: 31)
        let clearedSecond = try await cache.chapter(bookID: 1, chapterID: 32)
        let kept = try await cache.chapter(bookID: 2, chapterID: 33)
        let remaining = try await cache.statistics()
        XCTAssertNil(clearedFirst)
        XCTAssertNil(clearedSecond)
        XCTAssertNotNil(kept)
        XCTAssertEqual(remaining.chapterCount, 1)

        try await cache.clearAll()
        let emptySize = try await cache.totalSize()
        let emptyStatistics = try await cache.statistics()
        XCTAssertEqual(emptySize, 0)
        XCTAssertEqual(emptyStatistics.chapterCount, 0)
    }

    func testCacheDirectoryIsExcludedFromBackup() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ChapterCache(directory: directory)
        try await cache.store(bookID: 1, detail: detail(id: 41), document: document(id: 41))

        let values = try directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
        XCTAssertEqual(values.isExcludedFromBackup, true)
    }

    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    private func detail(id: Int, bookID: Int = 1, volumeID: Int = 1) -> ChapterDetail {
        ChapterDetail(
            id: id,
            bookID: bookID,
            volumeID: volumeID,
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

    private func document(id: Int, bookID: Int = 1, volumeID: Int = 1) -> ChapterDocument {
        ChapterDocument(
            id: id,
            bookID: bookID,
            volumeID: volumeID,
            title: "第\(id)章",
            chapterNo: id,
            bodyVersion: 1,
            blocks: [
                .paragraph(
                    ParagraphBlock(
                        number: 1,
                        text: "正文 \(id)",
                        indentEm: 2,
                        spacingBefore: 0,
                        spacingAfter: 12,
                        anchorRange: 0..<5
                    )
                )
            ],
            anchor: nil,
            anchorQuality: .none
        )
    }
}
