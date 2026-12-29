import XCTest
@testable import LKS

final class ReaderCatalogProgressTests: XCTestCase {
    func testParsesOnlyCompletedKeysForCurrentBook() {
        let volumes = [
            volume(id: 1, chapters: [
                chapter(101, volumeID: 1),
                chapter(102, volumeID: 1)
            ])
        ]
        let progress = ReaderCatalogProgress(
            bookID: 7,
            currentChapterID: nil,
            completedKeys: ["7:101", "8:102", "7:999", "7:abc", "bad"],
            volumes: volumes
        )

        XCTAssertEqual(progress.completedChapterIDs, [101, 999])
        XCTAssertEqual(progress.state(for: volumes[0].chapters[0]), .read)
        XCTAssertEqual(progress.state(for: volumes[0].chapters[1]), .unread)
    }

    func testCurrentChapterTakesPrecedenceOverCompletedAndLocked() {
        let volumes = [
            volume(id: 1, chapters: [
                chapter(101, volumeID: 1, access: .coin(price: 2, unlocked: false)),
                chapter(102, volumeID: 1)
            ])
        ]
        let progress = ReaderCatalogProgress(
            bookID: 7,
            currentChapterID: 101,
            completedKeys: ["7:101"],
            volumes: volumes
        )

        XCTAssertEqual(progress.state(for: volumes[0].chapters[0]), .current)
        XCTAssertEqual(progress.state(for: volumes[0].chapters[1]), .unread)
    }

    func testLockedChapterIsNeverCountedAsRead() {
        let volumes = [
            volume(id: 1, chapters: [
                chapter(101, volumeID: 1),
                chapter(102, volumeID: 1, access: .coin(price: 2, unlocked: false)),
                chapter(103, volumeID: 1, access: .braveRequired),
                chapter(104, volumeID: 1, access: .coin(price: 1, unlocked: true))
            ])
        ]
        let progress = ReaderCatalogProgress(
            bookID: 7,
            currentChapterID: 101,
            completedKeys: ["7:101", "7:102", "7:103", "7:104"],
            volumes: volumes
        )

        XCTAssertEqual(progress.state(for: volumes[0].chapters[1]), .locked(.coin(price: 2, unlocked: false)))
        XCTAssertEqual(progress.state(for: volumes[0].chapters[2]), .locked(.braveRequired))
        XCTAssertEqual(progress.state(for: volumes[0].chapters[3]), .read)
        XCTAssertEqual(progress.readChapterCount, 2)
        XCTAssertEqual(progress.totalChapterCount, 4)
        XCTAssertEqual(progress.progressFraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(progress.progressPercent, 50)
    }

    func testEmptyVolumesDoNotAffectTotals() {
        let volumes = [
            volume(id: 1, chapters: [chapter(101, volumeID: 1)]),
            volume(id: 2, chapters: []),
            volume(id: 3, chapters: [chapter(301, volumeID: 3)])
        ]
        let progress = ReaderCatalogProgress(
            bookID: 7,
            currentChapterID: 301,
            completedKeys: ["7:101"],
            volumes: volumes
        )

        XCTAssertEqual(progress.totalChapterCount, 2)
        XCTAssertEqual(progress.readChapterCount, 1)
        XCTAssertEqual(progress.progressFraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(progress.currentVolumeID, 3)
        XCTAssertEqual(progress.currentVolumeTitle, "卷3")
    }

    func testVolumeSummaryReportsReadLockedAndCurrent() {
        let volumes = [
            volume(id: 1, title: "第一卷", chapters: [
                chapter(101, volumeID: 1),
                chapter(102, volumeID: 1)
            ]),
            volume(id: 2, title: "第二卷", chapters: [
                chapter(201, volumeID: 2, access: .coin(price: 2, unlocked: false)),
                chapter(202, volumeID: 2)
            ])
        ]
        let progress = ReaderCatalogProgress(
            bookID: 7,
            currentChapterID: 202,
            completedKeys: ["7:101", "7:201"],
            volumes: volumes
        )

        let first = progress.summary(for: volumes[0])
        XCTAssertEqual(first.readCount, 2)
        XCTAssertEqual(first.totalCount, 2)
        XCTAssertEqual(first.lockedCount, 0)
        XCTAssertFalse(first.containsCurrentChapter)

        let second = progress.summary(for: volumes[1])
        XCTAssertEqual(second.readCount, 0)
        XCTAssertEqual(second.totalCount, 2)
        XCTAssertEqual(second.lockedCount, 1)
        XCTAssertTrue(second.containsCurrentChapter)
    }

    func testChaptersBeforeCurrentAreInferredRead() {
        let volumes = [
            volume(id: 1, chapters: [
                chapter(101, volumeID: 1),
                chapter(102, volumeID: 1),
                chapter(103, volumeID: 1),
                chapter(104, volumeID: 1)
            ])
        ]
        let progress = ReaderCatalogProgress(
            bookID: 7,
            currentChapterID: 103,
            completedKeys: [],
            volumes: volumes
        )

        XCTAssertEqual(progress.state(for: volumes[0].chapters[0]), .read)
        XCTAssertEqual(progress.state(for: volumes[0].chapters[1]), .read)
        XCTAssertEqual(progress.state(for: volumes[0].chapters[2]), .current)
        XCTAssertEqual(progress.state(for: volumes[0].chapters[3]), .unread)
        XCTAssertEqual(progress.readChapterCount, 2)
        XCTAssertEqual(progress.inferredReadChapterIDs, [101, 102])
    }

    func testLockedChaptersBeforeCurrentRemainLocked() {
        let volumes = [
            volume(id: 1, chapters: [
                chapter(101, volumeID: 1, access: .coin(price: 2, unlocked: false)),
                chapter(102, volumeID: 1),
                chapter(103, volumeID: 1)
            ])
        ]
        let progress = ReaderCatalogProgress(
            bookID: 7,
            currentChapterID: 103,
            completedKeys: [],
            volumes: volumes
        )

        XCTAssertEqual(progress.state(for: volumes[0].chapters[0]), .locked(.coin(price: 2, unlocked: false)))
        XCTAssertEqual(progress.state(for: volumes[0].chapters[1]), .read)
        XCTAssertEqual(progress.state(for: volumes[0].chapters[2]), .current)
        XCTAssertEqual(progress.readChapterCount, 1)
        XCTAssertEqual(progress.inferredReadChapterIDs, [102])
    }

    func testVisitedChapterStaysReadAfterJumpingBack() {
        let volumes = [
            volume(id: 1, chapters: [
                chapter(101, volumeID: 1),
                chapter(102, volumeID: 1),
                chapter(103, volumeID: 1)
            ])
        ]
        let progress = ReaderCatalogProgress(
            bookID: 7,
            currentChapterID: 101,
            completedKeys: [],
            volumes: volumes,
            visitedKeys: ["7:103", "8:102"]
        )

        XCTAssertEqual(progress.state(for: volumes[0].chapters[0]), .current)
        XCTAssertEqual(progress.state(for: volumes[0].chapters[1]), .unread)
        XCTAssertEqual(progress.state(for: volumes[0].chapters[2]), .read)
        XCTAssertEqual(progress.readChapterCount, 1)
    }

    func testLegacyReadingActivityDecodesWithoutVisitedChapters() throws {
        let json = """
        {"dailySeconds":{"2026-12-29":60},"bookSeconds":{"7":60},"bookTitles":{"7":"书"},"bookCovers":{},"completedChapters":["7:101"]}
        """
        let raw = try JSONDecoder().decode(RawReadingActivity.self, from: Data(json.utf8))
        XCTAssertEqual(raw.completedChapters, ["7:101"])
        XCTAssertNil(raw.visitedChapters)
    }

    func testProgressWithoutCurrentChapterOrChapters() {
        let empty = ReaderCatalogProgress(
            bookID: 7,
            currentChapterID: 999,
            completedKeys: [],
            volumes: [volume(id: 1, chapters: [])]
        )
        XCTAssertNil(empty.currentChapter)
        XCTAssertNil(empty.currentVolumeID)
        XCTAssertEqual(empty.totalChapterCount, 0)
        XCTAssertEqual(empty.progressFraction, 0)
        XCTAssertEqual(empty.progressPercent, 0)
    }

    private func volume(id: Int, title: String? = nil, chapters: [ChapterSummary]) -> Volume {
        Volume(id: id, title: title ?? "卷\(id)", chapterCount: chapters.count, chapters: chapters)
    }

    private func chapter(
        _ id: Int,
        volumeID: Int,
        access: ChapterAccess = .publicAccess
    ) -> ChapterSummary {
        ChapterSummary(
            id: id,
            bookID: 7,
            volumeID: volumeID,
            title: "第\(id)章",
            chapterNo: id,
            wordCount: 1000,
            access: access
        )
    }
}
