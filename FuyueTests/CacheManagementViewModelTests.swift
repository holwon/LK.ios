import XCTest
@testable import Fuyue

@MainActor
final class CacheManagementViewModelTests: XCTestCase {
    func testFormatBytesUsesMegabytes() {
        XCTAssertEqual(CacheManagementViewModel.formatBytes(0), "0 MB")
        XCTAssertEqual(CacheManagementViewModel.formatBytes(100), "<0.1 MB")
        XCTAssertEqual(CacheManagementViewModel.formatBytes(1_048_576), "1.0 MB")
        XCTAssertEqual(CacheManagementViewModel.formatBytes(1_572_864), "1.5 MB")
    }

    func testLoadCombinesChapterAndImageStatistics() async throws {
        let chapterDirectory = makeDirectory()
        let imageDirectory = makeDirectory()
        defer {
            try? FileManager.default.removeItem(at: chapterDirectory)
            try? FileManager.default.removeItem(at: imageDirectory)
        }

        let chapterCache = ChapterCache(directory: chapterDirectory)
        try await chapterCache.store(bookID: 1, detail: detail(id: 1), document: document(id: 1))
        let imageCache = ImageCache(directory: imageDirectory)
        try await imageCache.store(
            Data(repeating: 7, count: 1_048_576),
            for: URL(string: "https://example.test/a.jpg")!
        )
        let chapterBytes = try await chapterCache.statistics().totalBytes

        let model = CacheManagementViewModel()
        await model.load(chapterCache: chapterCache, imageCache: imageCache)

        XCTAssertEqual(model.chapterStatistics.chapterCount, 1)
        XCTAssertEqual(model.imageStatistics.imageCount, 1)
        XCTAssertEqual(model.imageStatistics.totalBytes, 1_048_576)
        XCTAssertEqual(model.totalBytes, chapterBytes + 1_048_576)
        XCTAssertEqual(model.chapterCountText, "1 章")
        XCTAssertEqual(model.imageCountText, "1 张")
        XCTAssertEqual(model.chapterSizeText, CacheManagementViewModel.formatBytes(chapterBytes))
        XCTAssertEqual(model.imageSizeText, "1.0 MB")
    }

    func testClearAllEmptiesBothCachesAndRefreshes() async throws {
        let chapterDirectory = makeDirectory()
        let imageDirectory = makeDirectory()
        defer {
            try? FileManager.default.removeItem(at: chapterDirectory)
            try? FileManager.default.removeItem(at: imageDirectory)
        }

        let chapterCache = ChapterCache(directory: chapterDirectory)
        try await chapterCache.store(bookID: 1, detail: detail(id: 1), document: document(id: 1))
        let imageCache = ImageCache(directory: imageDirectory)
        try await imageCache.store(
            Data(repeating: 7, count: 1024),
            for: URL(string: "https://example.test/a.jpg")!
        )

        let model = CacheManagementViewModel()
        await model.load(chapterCache: chapterCache, imageCache: imageCache)
        XCTAssertGreaterThan(model.totalBytes, 0)

        await model.clearAll(chapterCache: chapterCache, imageCache: imageCache)

        XCTAssertEqual(model.chapterStatistics.chapterCount, 0)
        XCTAssertEqual(model.imageStatistics.imageCount, 0)
        XCTAssertEqual(model.totalBytes, 0)
        XCTAssertEqual(model.totalSizeText, "0 MB")
        XCTAssertEqual(model.feedback, "已清除全部缓存")
        XCTAssertNil(model.errorMessage)

        let chapterStatistics = try await chapterCache.statistics()
        let imageStatistics = try await imageCache.statistics()
        XCTAssertEqual(chapterStatistics.chapterCount, 0)
        XCTAssertEqual(imageStatistics.imageCount, 0)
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
