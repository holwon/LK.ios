import Foundation

struct HotSearchItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let badge: String?
    let url: URL?

    init(id: String, title: String, badge: String? = nil, url: URL? = nil) {
        self.id = id
        self.title = title
        self.badge = badge
        self.url = url
    }
}

enum BookSearchScope: String, CaseIterable, Sendable {
    case currentChapter
    case wholeBook

    var title: String {
        switch self {
        case .currentChapter: "本章"
        case .wholeBook: "全书"
        }
    }
}

struct BookSearchHit: Hashable, Sendable {
    let chapterID: Int
    let chapterTitle: String
    let paragraphNo: Int
    let anchorOffset: Int
    let snippet: String
    let matchRange: Range<Int>

    init(
        chapterID: Int,
        chapterTitle: String,
        paragraphNo: Int,
        anchorOffset: Int,
        snippet: String,
        matchRange: Range<Int>
    ) {
        self.chapterID = chapterID
        self.chapterTitle = chapterTitle
        self.paragraphNo = paragraphNo
        self.anchorOffset = anchorOffset
        self.snippet = snippet
        self.matchRange = matchRange
    }
}

struct BookSearchChapterGroup: Identifiable, Hashable, Sendable {
    var id: Int { chapterID }
    let chapterID: Int
    let chapterTitle: String
    let hits: [BookSearchHit]

    init(chapterID: Int, chapterTitle: String, hits: [BookSearchHit] = []) {
        self.chapterID = chapterID
        self.chapterTitle = chapterTitle
        self.hits = hits
    }
}

struct BookSearchResult: Hashable, Sendable {
    let hitsByChapter: [BookSearchChapterGroup]
    let searchedCount: Int
    let skippedLockedCount: Int
    let failedCount: Int

    init(
        hitsByChapter: [BookSearchChapterGroup] = [],
        searchedCount: Int = 0,
        skippedLockedCount: Int = 0,
        failedCount: Int = 0
    ) {
        self.hitsByChapter = hitsByChapter
        self.searchedCount = searchedCount
        self.skippedLockedCount = skippedLockedCount
        self.failedCount = failedCount
    }

    static let empty = BookSearchResult()

    var totalHits: Int {
        hitsByChapter.reduce(0) { $0 + $1.hits.count }
    }

    var allHits: [BookSearchHit] {
        hitsByChapter.flatMap(\.hits)
    }
}
