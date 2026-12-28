import Foundation
import Testing
@testable import LKS

struct BookSearchEngineTests {
    private func makeDocument(_ texts: [(number: Int, text: String, anchor: Range<Int>)]) -> ChapterDocument {
        ChapterDocument(
            id: 1,
            bookID: 1,
            volumeID: 1,
            title: "第一章",
            chapterNo: 1,
            bodyVersion: 1,
            blocks: texts.map { item in
                .paragraph(
                    ParagraphBlock(
                        number: item.number,
                        text: item.text,
                        indentEm: 0,
                        spacingBefore: 0,
                        spacingAfter: 0,
                        anchorRange: item.anchor
                    )
                )
            },
            anchor: nil,
            anchorQuality: .none
        )
    }

    @Test func matchesChineseAndLatinCaseInsensitively() {
        let document = makeDocument([
            (1, "天空中有一只 Swift 飞过，swift 又回来了", 0..<36),
            (2, "另一个段落没有命中", 37..<46)
        ])
        let hits = BookSearchEngine.search(
            keyword: "swift",
            chapterID: 7,
            chapterTitle: "第七章",
            document: document
        )
        #expect(hits.count == 2)
        #expect(hits[0].chapterID == 7)
        #expect(hits[0].chapterTitle == "第七章")
        #expect(hits[0].anchorOffset == 7)
        #expect(hits[1].anchorOffset == 16)
        for hit in hits {
            let chars = Array(hit.snippet)
            let matched = String(chars[hit.matchRange])
            #expect(matched.caseInsensitiveCompare("swift") == .orderedSame)
        }
    }

    @Test func ignoresImageBlocksAndGeneratesSnippetPadding() {
        let text = String(repeating: "甲", count: 40) + "目标" + String(repeating: "乙", count: 40)
        let document = ChapterDocument(
            id: 2,
            bookID: 1,
            volumeID: 1,
            title: "第二章",
            chapterNo: 2,
            bodyVersion: 1,
            blocks: [
                .image(ImageBlock(assetID: 1, sourceURL: URL(string: "https://example.com/1.jpg")!, aspectRatio: 1, anchorOffset: nil)),
                .paragraph(
                    ParagraphBlock(
                        number: 3,
                        text: text,
                        indentEm: 0,
                        spacingBefore: 0,
                        spacingAfter: 0,
                        anchorRange: 10..<(10 + text.unicodeScalars.count)
                    )
                )
            ],
            anchor: nil,
            anchorQuality: .none
        )
        let hits = BookSearchEngine.search(
            keyword: "目标",
            chapterID: 2,
            chapterTitle: "第二章",
            document: document
        )
        #expect(hits.count == 1)
        #expect(hits[0].paragraphNo == 3)
        #expect(hits[0].anchorOffset == 50)
        #expect(hits[0].snippet.hasPrefix("…"))
        #expect(hits[0].snippet.hasSuffix("…"))
        let chars = Array(hits[0].snippet)
        #expect(String(chars[hits[0].matchRange]) == "目标")
    }

    @Test func capsHitsAtTwoHundred() {
        let text = String(repeating: "命中 ", count: 250)
        let document = makeDocument([(1, text, 0..<text.unicodeScalars.count)])
        let hits = BookSearchEngine.search(
            keyword: "命中",
            chapterID: 1,
            chapterTitle: "第一章",
            document: document
        )
        #expect(hits.count == BookSearchEngine.maxHitsPerBook)
    }

    @Test func groupsOutcomesInCatalogOrderAndCountsProblems() {
        let first = BookSearchEngine.ChapterOutcome(
            chapterID: 1,
            chapterTitle: "第一章",
            hits: [
                BookSearchHit(
                    chapterID: 1,
                    chapterTitle: "第一章",
                    paragraphNo: 1,
                    anchorOffset: 0,
                    snippet: "命中",
                    matchRange: 0..<2
                )
            ],
            skippedLocked: false,
            failed: false
        )
        let locked = BookSearchEngine.ChapterOutcome(
            chapterID: 2,
            chapterTitle: "第二章",
            hits: [],
            skippedLocked: true,
            failed: false
        )
        let failed = BookSearchEngine.ChapterOutcome(
            chapterID: 3,
            chapterTitle: "第三章",
            hits: [],
            skippedLocked: false,
            failed: true
        )
        let result = BookSearchEngine.group([failed, locked, first])
        #expect(result.hitsByChapter.map(\.chapterID) == [1])
        #expect(result.searchedCount == 2)
        #expect(result.skippedLockedCount == 1)
        #expect(result.failedCount == 1)
        #expect(result.totalHits == 1)
    }
}
