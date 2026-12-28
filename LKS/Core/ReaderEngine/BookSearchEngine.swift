import Foundation

enum BookSearchEngine {
    static let maxHitsPerBook = 200
    static let snippetPadding = 24
    static let maxConcurrentLoads = 3

    struct ChapterOutcome {
        let chapterID: Int
        let chapterTitle: String
        let hits: [BookSearchHit]
        let skippedLocked: Bool
        let failed: Bool
    }

    static func search(
        keyword: String,
        chapterID: Int,
        chapterTitle: String,
        document: ChapterDocument
    ) -> [BookSearchHit] {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return []
        }
        var hits: [BookSearchHit] = []
        for block in document.blocks {
            guard case .paragraph(let paragraph) = block else {
                continue
            }
            guard let anchorRange = paragraph.anchorRange else {
                continue
            }
            hits.append(
                contentsOf: searchParagraph(
                    text: paragraph.text,
                    keyword: trimmed,
                    chapterID: chapterID,
                    chapterTitle: chapterTitle,
                    paragraphNo: paragraph.number,
                    baseAnchor: anchorRange.lowerBound
                )
            )
            if hits.count >= maxHitsPerBook {
                return Array(hits.prefix(maxHitsPerBook))
            }
        }
        return hits
    }

    private static func searchParagraph(
        text: String,
        keyword: String,
        chapterID: Int,
        chapterTitle: String,
        paragraphNo: Int,
        baseAnchor: Int
    ) -> [BookSearchHit] {
        guard !text.isEmpty else {
            return []
        }
        var hits: [BookSearchHit] = []
        var searchStart = text.startIndex
        while let range = text.range(of: keyword, options: .caseInsensitive, range: searchStart..<text.endIndex) {
            let lower = text.distance(from: text.startIndex, to: range.lowerBound)
            let length = text.distance(from: range.lowerBound, to: range.upperBound)
            let snippet = makeSnippet(text: text, around: lower..<(lower + length))
            hits.append(
                BookSearchHit(
                    chapterID: chapterID,
                    chapterTitle: chapterTitle,
                    paragraphNo: paragraphNo,
                    anchorOffset: baseAnchor + lower,
                    snippet: snippet.text,
                    matchRange: snippet.highlight
                )
            )
            if hits.count >= maxHitsPerBook {
                break
            }
            searchStart = range.upperBound
        }
        return hits
    }

    private static func makeSnippet(text: String, around range: Range<Int>) -> (text: String, highlight: Range<Int>) {
        let scalars = Array(text.unicodeScalars)
        guard !scalars.isEmpty else {
            return ("", 0..<0)
        }
        let lower = min(max(range.lowerBound, 0), scalars.count)
        let upper = min(max(range.upperBound, lower), scalars.count)
        let start = max(0, lower - snippetPadding)
        let end = min(scalars.count, upper + snippetPadding)
        let prefix = start > 0 ? "…" : ""
        let suffix = end < scalars.count ? "…" : ""
        let body = String(String.UnicodeScalarView(scalars[start..<end]))
        let highlightLower = prefix.unicodeScalars.count + (lower - start)
        let highlightUpper = highlightLower + (upper - lower)
        return (prefix + body + suffix, highlightLower..<highlightUpper)
    }

    static func group(_ outcomes: [ChapterOutcome]) -> BookSearchResult {
        var groups: [BookSearchChapterGroup] = []
        var searchedCount = 0
        var skippedLockedCount = 0
        var failedCount = 0
        var totalHits = 0
        for outcome in outcomes {
            if outcome.failed {
                failedCount += 1
            } else {
                searchedCount += 1
            }
            if outcome.skippedLocked {
                skippedLockedCount += 1
            }
            guard !outcome.hits.isEmpty else {
                continue
            }
            guard totalHits + outcome.hits.count <= maxHitsPerBook else {
                let remaining = max(0, maxHitsPerBook - totalHits)
                groups.append(
                    BookSearchChapterGroup(
                        chapterID: outcome.chapterID,
                        chapterTitle: outcome.chapterTitle,
                        hits: Array(outcome.hits.prefix(remaining))
                    )
                )
                totalHits = maxHitsPerBook
                break
            }
            groups.append(
                BookSearchChapterGroup(
                    chapterID: outcome.chapterID,
                    chapterTitle: outcome.chapterTitle,
                    hits: outcome.hits
                )
            )
            totalHits += outcome.hits.count
        }
        return BookSearchResult(
            hitsByChapter: groups,
            searchedCount: searchedCount,
            skippedLockedCount: skippedLockedCount,
            failedCount: failedCount
        )
    }
}
