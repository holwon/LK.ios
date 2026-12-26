import XCTest
@testable import Fuyue

@MainActor
final class ReaderSettingsProgressTests: XCTestCase {
    func testSettingsDefaultsClampAndCodableRoundTrip() throws {
        let defaults = ReaderSettings()
        XCTAssertEqual(defaults.fontSize, 18)
        XCTAssertEqual(defaults.lineHeight, 2.0)
        XCTAssertEqual(defaults.theme, .white)
        XCTAssertEqual(defaults.contentWidth, .standard)
        XCTAssertFalse(defaults.traditionalChinese)

        let raw = ReaderSettings(
            fontSize: 99,
            lineHeight: 0.1,
            theme: .dark,
            contentWidth: .wide,
            traditionalChinese: true
        )
        let clamped = raw.clamped
        XCTAssertEqual(clamped.fontSize, 24)
        XCTAssertEqual(clamped.lineHeight, 1.2)

        let data = try JSONEncoder().encode(clamped)
        XCTAssertEqual(try JSONDecoder().decode(ReaderSettings.self, from: data), clamped)
    }

    func testSettingsStorePersistsClampedValues() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ReaderSettingsStore(directory: directory)

        try await store.save(
            ReaderSettings(
                fontSize: 10,
                lineHeight: 3,
                theme: .paper,
                contentWidth: .narrow,
                traditionalChinese: true
            )
        )

        let loaded = try await store.load()
        XCTAssertEqual(loaded?.fontSize, 14)
        XCTAssertEqual(loaded?.lineHeight, 2.2)
        XCTAssertEqual(loaded?.theme, .paper)
        XCTAssertEqual(loaded?.contentWidth, .narrow)
        XCTAssertTrue(loaded?.traditionalChinese == true)
    }

    func testCodePointAndUTF16ConversionHandlesEmojiAndChinese() {
        let text = "A😀中\u{3000}Z"
        XCTAssertEqual(text.codePointOffset(fromUTF16: 0), 0)
        XCTAssertEqual(text.codePointOffset(fromUTF16: 1), 1)
        XCTAssertEqual(text.codePointOffset(fromUTF16: 2), 1)
        XCTAssertEqual(text.codePointOffset(fromUTF16: 3), 2)
        XCTAssertEqual(text.codePointOffset(fromUTF16: text.utf16.count), 5)
        XCTAssertNil(text.codePointOffset(fromUTF16: -1))
        XCTAssertNil(text.codePointOffset(fromUTF16: text.utf16.count + 1))

        XCTAssertEqual(text.utf16Offset(fromCodePoint: 0), 0)
        XCTAssertEqual(text.utf16Offset(fromCodePoint: 1), 1)
        XCTAssertEqual(text.utf16Offset(fromCodePoint: 2), 3)
        XCTAssertEqual(text.utf16Offset(fromCodePoint: 5), text.utf16.count)
        XCTAssertNil(text.utf16Offset(fromCodePoint: 6))
        XCTAssertEqual("".codePointOffset(fromUTF16: 0), 0)
        XCTAssertEqual("".utf16Offset(fromCodePoint: 0), 0)
    }

    func testReadingAnchorMapMapsBlocksAndPages() {
        let anchorText = "　　第一段\n\n　　第二段"
        let document = makeDocument(anchorText: anchorText)
        let map = ReadingAnchorMap(document: document)

        XCTAssertNotNil(map)
        XCTAssertEqual(map?.block(at: 0)?.anchorRange, 2..<5)
        XCTAssertEqual(map?.block(at: 1)?.anchorRange, 6..<6)
        XCTAssertEqual(map?.block(at: 2)?.anchorRange, 9..<12)
        XCTAssertEqual(map?.anchorOffset(utf16Offset: 0, inBlock: 0), 2)
        XCTAssertEqual(map?.utf16Offset(forAnchorOffset: 2, inBlock: 0), 0)
        XCTAssertEqual(map?.utf16Offset(forAnchorOffset: 2), 2)

        let pages = [
            ReaderPage(index: 0, lines: [], images: [], anchorRange: 0..<5, text: ""),
            ReaderPage(index: 1, lines: [], images: [], anchorRange: 5..<11, text: "")
        ]
        let pageMap = ReadingAnchorMap(
            text: anchorText,
            blocks: map?.blocks ?? [],
            pages: pages
        )
        XCTAssertEqual(pageMap.pageIndex(forAnchorOffset: 4), 0)
        XCTAssertEqual(pageMap.pageIndex(forAnchorOffset: 5), 1)
        XCTAssertEqual(pageMap.pageIndex(forAnchorOffset: 99), 1)
        XCTAssertEqual(pageMap.anchorOffset(forPageIndex: 1), 5)
        XCTAssertEqual(pageMap.blockIndex(forAnchorOffset: 9), 2)
    }

    func testRestoreEntryUsesAnchorWhenVersionMatches() {
        let document = makeDocument(anchorText: "　　第一段\n\n　　第二段")
        let progress = makeProgress(
            chapterID: document.id,
            bodyVersion: 2,
            textSha256: "sha-2",
            offset: 8,
            percent: 40
        )

        let entry = ReaderViewModel.makeRestoreEntry(document: document, progress: progress)

        XCTAssertEqual(entry?.anchorOffset, 8)
        XCTAssertEqual(entry?.progressPercent, 40)
    }

    func testRestoreEntryFallsBackToPercentWhenVersionMismatches() {
        let document = makeDocument(anchorText: "　　第一段\n\n　　第二段")
        let progress = makeProgress(
            chapterID: document.id,
            bodyVersion: 1,
            textSha256: "sha-2",
            offset: 8,
            percent: 35
        )

        let entry = ReaderViewModel.makeRestoreEntry(document: document, progress: progress)

        XCTAssertNil(entry?.anchorOffset)
        XCTAssertEqual(entry?.progressPercent, 35)
    }

    func testRestoreEntryClampsOutOfRangeOffset() {
        let document = makeDocument(anchorText: "　　第一段\n\n　　第二段")
        let progress = makeProgress(
            chapterID: document.id,
            bodyVersion: 2,
            textSha256: "sha-2",
            offset: 999,
            percent: 90
        )

        let entry = ReaderViewModel.makeRestoreEntry(document: document, progress: progress)

        XCTAssertEqual(entry?.anchorOffset, document.anchor?.charCount)
    }

    func testProgressStoreDebouncesAndPersists() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ProgressStore(directory: directory, debounce: .milliseconds(20))

        await store.scheduleSave(makeProgress(chapterID: 7, offset: 12))
        let immediate = try await store.progress(bookID: 1)
        XCTAssertNil(immediate)

        try await Task.sleep(for: .milliseconds(150))

        let saved = try await store.progress(bookID: 1)
        XCTAssertEqual(saved?.chapterID, 7)
        XCTAssertEqual(saved?.absoluteTextOffset, 12)
    }

    func testProgressStoreFlushWritesPendingImmediately() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ProgressStore(directory: directory, debounce: .seconds(5))

        await store.scheduleSave(makeProgress(chapterID: 9, offset: 3))
        await store.flush()

        let saved = try await store.progress(bookID: 1)
        XCTAssertEqual(saved?.chapterID, 9)
    }

    private func makeDocument(anchorText: String) -> ChapterDocument {
        let first = "第一段"
        let second = "第二段"
        return ChapterDocument(
            id: 7,
            bookID: 1,
            volumeID: 2,
            title: "第七章",
            chapterNo: 7,
            bodyVersion: 2,
            blocks: [
                .paragraph(
                    ParagraphBlock(
                        number: 1,
                        text: first,
                        indentEm: 2,
                        spacingBefore: 0,
                        spacingAfter: 12,
                        anchorRange: 0..<3
                    )
                ),
                .image(
                    ImageBlock(
                        assetID: 3,
                        sourceURL: URL(string: "https://example.test/3.jpg")!,
                        aspectRatio: 1.5,
                        anchorOffset: 3
                    )
                ),
                .paragraph(
                    ParagraphBlock(
                        number: 2,
                        text: second,
                        indentEm: 2,
                        spacingBefore: 0,
                        spacingAfter: 12,
                        anchorRange: 4..<7
                    )
                )
            ],
            anchor: ReadingAnchor(
                coordinateVersion: "reading-text-v1",
                bodyVersion: 2,
                text: anchorText,
                textSha256: "sha-2",
                charCount: anchorText.unicodeScalars.count
            ),
            anchorQuality: .paragraphOnly
        )
    }

    private func makeProgress(
        chapterID: Int,
        bodyVersion: Int = 2,
        textSha256: String = "sha-2",
        offset: Int,
        percent: Double = 50
    ) -> ReadingProgress {
        ReadingProgress(
            bookID: 1,
            chapterID: chapterID,
            volumeID: 2,
            coordinateVersion: "reading-text-v1",
            bodyVersion: bodyVersion,
            textSha256: textSha256,
            absoluteTextOffset: offset,
            progressPercent: percent,
            anchorAvailable: true,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
    }
}
