import XCTest
@testable import Fuyue

final class ImageCacheTests: XCTestCase {
    func testStoreAndReadImage() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ImageCache(directory: directory)
        let url = URL(string: "https://example.test/cover.jpg")!
        let data = Data(repeating: 7, count: 128)
        try await cache.store(data, for: url)

        let cached = try await cache.data(for: url)
        XCTAssertEqual(cached, data)
    }

    func testExpiredImageIsNotReturned() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ImageCache(directory: directory)
        let url = URL(string: "https://example.test/old.jpg")!
        let savedAt = Date(timeIntervalSince1970: 0)
        try await cache.store(Data(repeating: 1, count: 64), for: url, savedAt: savedAt)

        let expired = try await cache.data(for: url, now: savedAt.addingTimeInterval(31 * 24 * 60 * 60))
        let fresh = try await cache.data(for: url, now: savedAt.addingTimeInterval(29 * 24 * 60 * 60))
        XCTAssertNil(expired)
        XCTAssertNotNil(fresh)
    }

    func testLRUEvictsLeastRecentlyUsedImage() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let t0 = Date()
        let t1 = t0.addingTimeInterval(10)
        let t2 = t0.addingTimeInterval(20)
        let t3 = t0.addingTimeInterval(30)

        let cache = ImageCache(directory: directory, capacity: 800)
        let first = URL(string: "https://example.test/a.jpg")!
        let second = URL(string: "https://example.test/b.jpg")!
        let third = URL(string: "https://example.test/c.jpg")!
        try await cache.store(Data(repeating: 1, count: 400), for: first, savedAt: t0)
        try await cache.store(Data(repeating: 2, count: 400), for: second, savedAt: t1)
        _ = try await cache.data(for: first, now: t2)
        try await cache.store(Data(repeating: 3, count: 400), for: third, savedAt: t3)

        let evicted = try await cache.data(for: second)
        let touched = try await cache.data(for: first)
        let newest = try await cache.data(for: third)
        XCTAssertNil(evicted)
        XCTAssertNotNil(touched)
        XCTAssertNotNil(newest)
    }

    func testStatisticsAndClearAll() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let cache = ImageCache(directory: directory)
        try await cache.store(
            Data(repeating: 1, count: 100),
            for: URL(string: "https://example.test/1.jpg")!
        )
        try await cache.store(
            Data(repeating: 2, count: 200),
            for: URL(string: "https://example.test/2.jpg")!
        )

        let statistics = try await cache.statistics()
        let totalSize = try await cache.totalSize()
        XCTAssertEqual(statistics.chapterCount, 0)
        XCTAssertEqual(statistics.imageCount, 2)
        XCTAssertEqual(statistics.totalBytes, 300)
        XCTAssertEqual(statistics.totalBytes, totalSize)

        try await cache.clearAll()
        let emptySize = try await cache.totalSize()
        let emptyStatistics = try await cache.statistics()
        XCTAssertEqual(emptySize, 0)
        XCTAssertEqual(emptyStatistics.imageCount, 0)
    }

    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }
}
