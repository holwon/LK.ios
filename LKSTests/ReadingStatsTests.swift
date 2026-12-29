import Foundation
import XCTest
@testable import LKS

final class ReadingStatsAggregatorTests: XCTestCase {
    func testSnapshotBucketsByDayAndComputesStreak() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Formatting.date(fromKey: "2026-12-28")!
        let raw = RawReadingActivity(
            dailySeconds: [
                "2026-12-28": 3600,
                "2026-12-27": 1800,
                "2026-12-26": 600,
                "2026-12-20": 900
            ],
            bookSeconds: [1338: 6000],
            bookTitles: [1338: "药火煅刀"],
            bookCovers: [1338: "https://img.example.test/cover.jpg"],
            completedChapters: ["1338:324572", "1338:324573"]
        )

        let snapshot = ReadingStatsAggregator.snapshot(raw: raw, now: now, calendar: calendar)

        XCTAssertEqual(snapshot.totalSeconds, 6900)
        XCTAssertEqual(snapshot.todaySeconds, 3600)
        XCTAssertEqual(snapshot.streakDays, 3)
        XCTAssertEqual(snapshot.readingDays, 4)
        XCTAssertEqual(snapshot.completedChapters, 2)
        XCTAssertEqual(snapshot.topBooks.count, 1)
        XCTAssertEqual(snapshot.topBooks.first?.title, "药火煅刀")
        XCTAssertEqual(snapshot.topBooks.first?.coverURL?.absoluteString, "https://img.example.test/cover.jpg")
    }

    func testStreakStartsFromYesterdayWhenTodayHasNoReading() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Formatting.date(fromKey: "2026-12-28")!
        let raw = RawReadingActivity(dailySeconds: ["2026-12-27": 600, "2026-12-26": 600])

        let snapshot = ReadingStatsAggregator.snapshot(raw: raw, now: now, calendar: calendar)

        XCTAssertEqual(snapshot.streakDays, 2)
    }

    func testRangeSnapshotAggregatesSelectedDays() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Formatting.date(fromKey: "2026-12-28")!
        let raw = RawReadingActivity(
            dailySeconds: [
                "2026-12-28": 1000,
                "2026-12-22": 2000,
                "2026-11-01": 9000
            ]
        )

        let week = ReadingStatsAggregator.rangeSnapshot(raw: raw, range: .week, now: now, calendar: calendar)
        let all = ReadingStatsAggregator.rangeSnapshot(raw: raw, range: .all, now: now, calendar: calendar)

        XCTAssertEqual(week.rangeSeconds, 3000)
        XCTAssertEqual(all.rangeSeconds, 12000)
    }

    func testChartBucketsCoverSevenDaysForWeekRange() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Formatting.date(fromKey: "2026-12-28")!
        let raw = RawReadingActivity(dailySeconds: ["2026-12-28": 600])

        let buckets = ReadingStatsAggregator.chartBuckets(raw: raw, range: .week, calendar: calendar, now: now)

        XCTAssertEqual(buckets.count, 7)
        XCTAssertEqual(buckets.last?.seconds, 600)
    }
}

@MainActor
final class ReadingTimeTrackerTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("reading-time-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
        try super.tearDownWithError()
    }

    func testRecordsSegmentAndDeduplicatesCompletedChapters() async throws {
        let store = ReadingActivityStore(directory: directory, flushInterval: .seconds(60))
        let tracker = ReadingTimeTracker(store: store, tickInterval: .milliseconds(40), idleTimeout: .milliseconds(120))

        tracker.configure(bookID: 1338, bookTitle: "药火煅刀", coverURL: nil)
        tracker.startTracking()
        try await Task.sleep(for: .milliseconds(100))
        tracker.pauseTracking()
        try await Task.sleep(for: .milliseconds(60))

        tracker.markChapterCompleted(324572)
        tracker.markChapterCompleted(324572)
        await tracker.settle()
        await store.flush()

        let raw = await store.snapshot()
        XCTAssertGreaterThan(raw.dailySeconds.values.reduce(0, +), 0)
        XCTAssertEqual(raw.bookTitles[1338], "药火煅刀")
        XCTAssertEqual(raw.completedChapters.filter { $0 == "1338:324572" }.count, 1)
    }

    func testMarkChapterVisitedDeduplicatesAndPersists() async throws {
        let store = ReadingActivityStore(directory: directory, flushInterval: .seconds(60))
        let tracker = ReadingTimeTracker(store: store, tickInterval: .seconds(60))

        tracker.configure(bookID: 1338, bookTitle: "药火煅刀", coverURL: nil)
        tracker.markChapterVisited(324572)
        tracker.markChapterVisited(324572)
        tracker.markChapterVisited(324573)
        await tracker.settle()
        await store.flush()

        let raw = await store.snapshot()
        XCTAssertEqual(raw.visitedChapters, ["1338:324572", "1338:324573"])
        XCTAssertTrue(raw.completedChapters.isEmpty)
    }

    func testIdlePauseStopsRecordingUntilInteraction() async throws {
        let store = ReadingActivityStore(directory: directory, flushInterval: .seconds(60))
        let tracker = ReadingTimeTracker(store: store, tickInterval: .milliseconds(20), idleTimeout: .milliseconds(60))

        tracker.configure(bookID: 1, bookTitle: "书", coverURL: nil)
        tracker.startTracking()
        try await Task.sleep(for: .milliseconds(220))
        await tracker.settle()

        let pausedRaw = await store.snapshot()
        let pausedTotal = pausedRaw.dailySeconds.values.reduce(0, +)

        try await Task.sleep(for: .milliseconds(120))
        let stillPausedTotal = (await store.snapshot()).dailySeconds.values.reduce(0, +)
        XCTAssertEqual(pausedTotal, stillPausedTotal, "空闲暂停后不应继续累计时长")

        tracker.registerInteraction()
        try await Task.sleep(for: .milliseconds(120))
        await tracker.settle()
        let resumedTotal = (await store.snapshot()).dailySeconds.values.reduce(0, +)
        XCTAssertGreaterThan(resumedTotal, stillPausedTotal)
    }

    func testStopFlushesPendingSegment() async throws {
        let store = ReadingActivityStore(directory: directory, flushInterval: .seconds(60))
        let tracker = ReadingTimeTracker(store: store, tickInterval: .seconds(60))

        tracker.configure(bookID: 1, bookTitle: "书", coverURL: nil)
        tracker.startTracking()
        try await Task.sleep(for: .milliseconds(60))
        tracker.stop()
        await tracker.settle()
        await store.flush()

        let raw = await store.snapshot()
        XCTAssertGreaterThan(raw.dailySeconds.values.reduce(0, +), 0)
        XCTAssertFalse(tracker.isTracking)
    }
}

actor ReadingActivityStoreTests {
    static func runIsolationCheck(directory: URL) async throws {
        let store = ReadingActivityStore(directory: directory, flushInterval: .seconds(60))
        await store.recordReading(seconds: 600, bookID: 1, bookTitle: "甲", at: Formatting.date(fromKey: "2026-12-28")!)
        let first = await store.snapshot()
        XCTAssertEqual(first.dailySeconds["2026-12-28"], 600)

        await store.clear()
        let cleared = await store.snapshot()
        XCTAssertTrue(cleared.dailySeconds.isEmpty)
    }
}
